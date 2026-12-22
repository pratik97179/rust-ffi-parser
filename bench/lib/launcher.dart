import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'experiment.dart';
import 'phones.dart';
import 'schema.dart';

/// Runs an experiment on one phone and saves everything it produced.
class Launcher {
  Launcher({
    required this.experiment,
    required this.phone,
    required this.build,
    required Directory results,
    this.timeout = const Duration(minutes: 20),
  }) {
    final info = File('${build.path}/build.json').readAsStringSync();
    _build = jsonDecode(info) as Map<String, dynamic>;
    final time = DateTime.now().toUtc().toIso8601String();
    final compact = '${time.substring(0, 19).replaceAll(RegExp('[-:]'), '')}Z';
    runId =
        '$compact-${experiment.id}-${phone.platform}-'
        '${(_build['commit'] as String).substring(0, 7)}';
    folder = Directory('${results.path}/$runId')..createSync(recursive: true);
  }

  final Experiment experiment;
  final Phone phone;

  /// A folder made by `bin/build.dart`.
  final Directory build;

  /// The longest time that one launch may take.
  final Duration timeout;

  late final Map<String, dynamic> _build;
  late final String runId;
  late final Directory folder;

  late final _raw = Directory('${folder.path}/raw');
  late final _events = File('${folder.path}/events.ndjson');
  late final _launches = File('${folder.path}/launches.ndjson');
  int _launch = 0;
  int _total = 0;
  int _failures = 0;

  /// Returns the number of launches that failed.
  Future<int> run() async {
    final started = DateTime.now().toUtc();
    final device = await phone.describe();
    _writeManifest({'status': 'running'}, device, started);
    _say('Run $runId on ${device['model']}, ${device['os']}');

    final timed = experiment.rounds(countsAllocations: false);
    final counted = experiment.rounds(countsAllocations: true);
    _total = [...timed, ...counted].fold(0, (sum, cells) => sum + cells.length);

    await phone.install(Directory('${build.path}/timing'));
    await _prepareDocuments();
    await _runRounds(timed);
    if (counted.isNotEmpty) {
      await phone.install(Directory('${build.path}/counting'));
      await _runRounds(counted);
    }

    final files = _mergeResults();
    _writeManifest(
      {'status': 'complete', 'failures': _failures, 'files': files},
      device,
      started,
    );
    _say('Finished with $_failures failed launches: ${folder.path}');
    return _failures;
  }

  Future<void> _prepareDocuments() async {
    for (final dataset in experiment.datasets) {
      _say('Preparing $dataset');
      final job = Job(
        runId: runId,
        launch: 0,
        mode: Mode.prepare,
        dataset: dataset,
        strategy: '',
        arm: '',
        logSteps: true,
        folder: phone.folder,
      );
      final outcome = await _start(job, dataset);
      if (outcome != 'finished') {
        throw StateError('$dataset could not be prepared: $outcome');
      }
    }
  }

  Future<void> _runRounds(List<List<Cell>> rounds) async {
    for (final cells in rounds) {
      for (final cell in cells) {
        await Future<void>.delayed(experiment.rest);
        await _runCell(cell);
      }
      // Saved after every round, so that an interruption loses little.
      _raw.createSync();
      try {
        await phone.collect(runId, _raw);
      } on ProcessException catch (error) {
        _say('Results could not be copied yet: ${error.message}');
      }
    }
  }

  Future<void> _runCell(Cell cell) async {
    final job = Job(
      runId: runId,
      launch: ++_launch,
      mode: cell.mode,
      dataset: cell.dataset,
      strategy: cell.arm.strategy,
      arm: cell.arm.name,
      logSteps: cell.arm.logSteps,
      folder: phone.folder,
    );
    final label =
        '[$_launch/$_total] ${cell.dataset} ${cell.arm.name} '
        '${cell.mode.name}';
    final before = await phone.conditions();
    final clock = Stopwatch()..start();
    final outcome = await _start(job, label);
    final wallMs = clock.elapsedMilliseconds;
    if (outcome != 'finished') _failures++;
    _append(_launches, {
      ...job.toJson()..remove('folder'),
      'outcome': outcome,
      'wallMs': wallMs,
      'before': before,
      'after': await phone.conditions(),
    });
  }

  /// Starts the app once and returns `finished`, or what went wrong.
  Future<String> _start(Job job, String label) async {
    String? outcome;
    void onLine(String line) {
      final start = line.indexOf(eventPrefix);
      if (start < 0) return;
      final Map<String, dynamic> event;
      try {
        event = jsonDecode(
          line.substring(start + eventPrefix.length),
        ) as Map<String, dynamic>;
      } on FormatException {
        _say('$label: unreadable event');
        return;
      }
      // The phone's log can still hold the last event of an earlier launch.
      if (event['launch'] != job.launch) return;
      _append(_events, {
        'at': DateTime.now().toUtc().toIso8601String(),
        ...event,
      });
      final name = event['event'] as String;
      if (name == 'finished') outcome = name;
      if (name == 'failed') outcome = 'failed: ${event['reason']}';
      _say('$label: ${_describe(event)}');
    }

    try {
      await phone.launch(
        job,
        onLine: onLine,
        isDone: () => outcome != null,
        timeout: timeout,
      );
    } on TimeoutException {
      outcome ??= 'timed out';
    } on ProcessException catch (error) {
      outcome ??= 'could not start: ${error.message}';
    }
    final result = outcome ?? 'stopped without a result';
    if (result != 'finished') _say('$label: $result');
    return result;
  }

  /// Joins the files of single launches into one file for each mode, and
  /// returns the hash of every file.
  Map<String, String> _mergeResults() {
    final records = <int, String>{};
    if (_raw.existsSync()) {
      for (final file in _raw.listSync(recursive: true).whereType<File>()) {
        final name = file.uri.pathSegments.last;
        if (!name.endsWith('.json')) continue;
        records[int.parse(name.split('.').first)] = file.readAsStringSync();
      }
    }
    for (final launch in records.keys.toList()..sort()) {
      final record = jsonDecode(records[launch]!) as Map<String, dynamic>;
      _append(File('${folder.path}/${record['mode']}.ndjson'), record);
    }
    final missing = _launch - _failures - records.length;
    if (missing != 0) {
      throw StateError('$missing results are missing. See ${_raw.path}');
    }
    if (_raw.existsSync()) _raw.deleteSync(recursive: true);
    return {
      for (final file in folder.listSync().whereType<File>())
        if (file.path.endsWith('.ndjson'))
          file.uri.pathSegments.last:
              '${sha256.convert(file.readAsBytesSync())}',
    };
  }

  void _writeManifest(
    Map<String, Object?> state,
    Map<String, Object?> device,
    DateTime started,
  ) {
    const encoder = JsonEncoder.withIndent('  ');
    final manifest = {
      'schemaVersion': schemaVersion,
      'runId': runId,
      ...state,
      'startedAt': started.toIso8601String(),
      'savedAt': DateTime.now().toUtc().toIso8601String(),
      'platform': phone.platform,
      'device': device,
      'build': _build,
      'experiment': experiment.json,
    };
    File('${folder.path}/manifest.json')
        .writeAsStringSync('${encoder.convert(manifest)}\n');
  }

  static void _append(File file, Map<String, Object?> record) =>
      file.writeAsStringSync('${jsonEncode(record)}\n', mode: FileMode.append);

  static void _say(String text) {
    final time = DateTime.now().toIso8601String().substring(11, 19);
    stdout.writeln('$time $text');
  }

  static String _describe(Map<String, dynamic> event) {
    switch (event['event']) {
      case 'warm' when event['operationNs'] != null:
        return 'warmed up, ${_milliseconds(event['operationNs'])} each, '
            '${event['batch']} in a batch';
      case 'window':
        return 'window ${event['number']} of ${event['of']}, median '
            '${_milliseconds(event['medianNs'])} from ${event['samples']} '
            'samples (provisional)';
      case 'stages':
        final share = event['share'] as Map<String, dynamic>;
        return 'stages ${[for (final entry in share.entries) '${entry.key} ${entry.value}%'].join(', ')}';
      default:
        return event['event'] as String;
    }
  }

  static String _milliseconds(Object? nanoseconds) =>
      '${((nanoseconds! as int) / 1e6).toStringAsPrecision(4)} ms';
}
