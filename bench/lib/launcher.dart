import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'experiment.dart';
import 'phones.dart';
import 'schema.dart';

/// Runs an experiment on one phone and saves everything it produced.
class Launcher {
  /// Starts a new run in [results].
  Launcher({
    required this.experiment,
    required this.phone,
    required this.build,
    required Directory results,
    this.timeout = const Duration(minutes: 20),
  }) : _build = _readJson('${build.path}/build.json'),
       _started = DateTime.now().toUtc() {
    final time = DateTime.now().toUtc().toIso8601String();
    final compact = '${time.substring(0, 19).replaceAll(RegExp('[-:]'), '')}Z';
    runId =
        '$compact-${experiment.id}-${phone.platform}-'
        '${(_build['commit'] as String).substring(0, 7)}';
    folder = Directory('${results.path}/$runId')..createSync(recursive: true);
  }

  /// Continues the stopped run in [folder] after its last recorded launch.
  factory Launcher.resume({
    required Directory folder,
    required Phone phone,
    required Directory build,
  }) => Launcher._resume(
    folder,
    phone,
    build,
    _readJson('${folder.path}/manifest.json'),
  );

  Launcher._resume(
    this.folder,
    this.phone,
    this.build,
    Map<String, dynamic> manifest,
  ) : timeout = const Duration(minutes: 20),
      experiment = Experiment(manifest['experiment'] as Map<String, dynamic>),
      runId = manifest['runId'] as String,
      _build = _readJson('${build.path}/build.json'),
      _started = DateTime.parse(manifest['startedAt'] as String),
      _device = manifest['device'] as Map<String, dynamic> {
    void check(bool condition, String problem) {
      if (!condition) throw StateError('$runId cannot continue: $problem');
    }

    check(manifest['schemaVersion'] == schemaVersion, 'its version is unknown');
    check(manifest['status'] == 'running', 'it is already complete');
    check(manifest['platform'] == phone.platform, 'it used another phone');
    check(
      jsonEncode(manifest['build']) == jsonEncode(_build),
      'it used another build',
    );
    _continuedAt
      ..addAll((manifest['continuedAt'] as List<dynamic>).cast<String>())
      ..add(DateTime.now().toUtc().toIso8601String());
    if (!_launches.existsSync()) return;
    for (final line in _launches.readAsLinesSync()) {
      _recorded++;
      final launch = jsonDecode(line) as Map<String, dynamic>;
      if (launch['outcome'] != 'finished') _failures++;
    }
  }

  final Experiment experiment;
  final Phone phone;

  /// A folder made by `bin/build.dart`.
  final Directory build;

  /// The longest time that one launch may take.
  final Duration timeout;

  final Map<String, dynamic> _build;
  final DateTime _started;

  /// When the run was continued after a stop.
  final _continuedAt = <String>[];

  /// What the phone says about itself. Known from the start in a continued run.
  Map<String, Object?>? _device;

  late final String runId;
  late final Directory folder;

  late final _raw = Directory('${folder.path}/raw');
  late final _events = File('${folder.path}/events.ndjson');
  late final _launches = File('${folder.path}/launches.ndjson');
  int _launch = 0;

  /// Launches that an earlier part of this run recorded.
  int _recorded = 0;
  int _total = 0;
  int _failures = 0;

  /// Returns the number of launches that failed.
  Future<int> run() async {
    await _waitForPhone();
    final device = await phone.describe();
    if (jsonEncode(_device ?? device) != jsonEncode(device)) {
      throw StateError(
        '$runId cannot continue: the phone or its system changed',
      );
    }
    _device = device;
    _writeManifest({'status': 'running'});
    _say('Run $runId on ${device['model']}, ${device['os']}');
    if (_recorded > 0) _say('Continuing after launch $_recorded');

    final timed = experiment.rounds(countsAllocations: false);
    final counted = experiment.rounds(countsAllocations: true);
    _total = [...timed, ...counted].fold(0, (sum, cells) => sum + cells.length);

    await phone.install(Directory('${build.path}/timing'));
    await _prepareDocuments();
    await _runRounds(timed);
    if (counted.isNotEmpty) {
      await _waitForPhone();
      await phone.install(Directory('${build.path}/counting'));
      await _runRounds(counted);
    }

    // Covers a round whose results could not be copied when it ended.
    await _waitForPhone();
    await _collect();
    final files = _mergeResults();
    _writeManifest({
      'status': 'complete',
      'failures': _failures,
      'files': files,
    });
    _raw.deleteSync(recursive: true);
    _say('Finished with $_failures failed launches: ${folder.path}');
    return _failures;
  }

  /// Returns once the phone is connected and unlocked.
  Future<void> _waitForPhone() async {
    if (await phone.isReady()) return;
    _say('Waiting for the phone. Connect and unlock it.');
    do {
      await Future<void>.delayed(const Duration(seconds: 5));
    } while (!await phone.isReady());
    _say('The phone is back');
  }

  Future<void> _collect() {
    _raw.createSync();
    return phone.collect(runId, _raw);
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
        if (++_launch <= _recorded) continue;
        await _runCell(cell);
      }
      if (_launch <= _recorded) continue;
      // Saved after every round, so that an interruption loses little.
      try {
        await _collect();
      } on ProcessException catch (error) {
        _say('Results could not be copied yet: ${error.message}');
      }
    }
  }

  /// Runs one launch, and repeats it if the phone went away or the app left the
  /// screen meanwhile.
  Future<void> _runCell(Cell cell) async {
    final job = Job(
      runId: runId,
      launch: _launch,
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
    while (true) {
      try {
        final before = await phone.conditions();
        final clock = Stopwatch()..start();
        final outcome = await _start(job, label);
        final wallMs = clock.elapsedMilliseconds;
        final after = await phone.conditions();
        final [isReady, _] = await Future.wait([
          phone.isReady(),
          Future<bool>.delayed(experiment.rest, () => true),
        ]);
        if (!isReady || outcome == 'interrupted') {
          _say('$label: interrupted, will be repeated');
          await _waitForPhone();
          continue;
        }
        if (outcome != 'finished') _failures++;
        _append(_launches, {
          ...job.toJson()..remove('folder'),
          'outcome': outcome,
          'wallMs': wallMs,
          'before': before,
          'after': after,
        });
        return;
      } on ProcessException catch (error) {
        _say('$label: phone conditions could not be read: ${error.message}');
        await Future<void>.delayed(experiment.rest);
        await _waitForPhone();
      }
    }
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
      if (name == 'finished' || name == 'interrupted') outcome = name;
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
    for (final file in _raw.listSync(recursive: true).whereType<File>()) {
      final name = file.uri.pathSegments.last;
      if (!name.endsWith('.json')) continue;
      records[int.parse(name.split('.').first)] = file.readAsStringSync();
    }
    final missing = _launch - _failures - records.length;
    if (missing != 0) {
      throw StateError('$missing results are missing. See ${_raw.path}');
    }
    final modes = <String, StringBuffer>{};
    for (final launch in records.keys.toList()..sort()) {
      final record = jsonDecode(records[launch]!) as Map<String, dynamic>;
      modes
          .putIfAbsent(record['mode'] as String, StringBuffer.new)
          .writeln(jsonEncode(record));
    }
    for (final MapEntry(key: mode, value: lines) in modes.entries) {
      File('${folder.path}/$mode.ndjson').writeAsStringSync('$lines');
    }
    return {
      for (final file in folder.listSync().whereType<File>())
        if (file.path.endsWith('.ndjson'))
          file.uri.pathSegments.last:
              '${sha256.convert(file.readAsBytesSync())}',
    };
  }

  void _writeManifest(Map<String, Object?> state) {
    const encoder = JsonEncoder.withIndent('  ');
    final manifest = {
      'schemaVersion': schemaVersion,
      'runId': runId,
      ...state,
      'startedAt': _started.toIso8601String(),
      'continuedAt': _continuedAt,
      'savedAt': DateTime.now().toUtc().toIso8601String(),
      'platform': phone.platform,
      'device': _device,
      'build': _build,
      'experiment': experiment.json,
    };
    File('${folder.path}/manifest.json')
        .writeAsStringSync('${encoder.convert(manifest)}\n');
  }

  static Map<String, dynamic> _readJson(String path) =>
      jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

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
