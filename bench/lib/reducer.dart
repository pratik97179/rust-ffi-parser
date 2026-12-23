import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';

import 'experiment.dart';
import 'random.dart';
import 'schema.dart';
import 'statistics.dart';

/// The smallest difference between two strategies that counts.
const _meaningful = 0.1;

/// The smallest slowdown that counts as a regression.
const _regression = 0.05;

/// Frame times at 120 Hz and 60 Hz.
const _framesNs = {'8.33ms': 1e9 / 120, '16.67ms': 1e9 / 60};

typedef _Record = Map<String, dynamic>;

/// Turns the raw files of one run into a summary. Throws a [FormatException]
/// when the run cannot be trusted.
///
/// [baseline] is an earlier run to look for regressions against. The noise
/// floor comes from this run if it compares a strategy with itself, or else from
/// [calibration], the summary of a run that did.
Map<String, Object?> reduceRun(
  Directory folder, {
  Directory? baseline,
  Map<String, dynamic>? calibration,
}) {
  final run = _Run.load(folder);
  final random = SplitMix64(run.experiment.seed);
  final cells = run.estimateCells(random);

  final comparisons = <Map<String, Object?>>[];
  final crossovers = <Map<String, Object?>>[];
  final noise = <double>[];
  for (final pass in run.experiment.passes) {
    final [base, ...others] = pass.arms;
    for (final arm in others) {
      final bySize = <int, Ratio>{};
      for (final dataset in pass.datasets) {
        final cell = cells[_key(pass.mode, dataset, arm.name)];
        final baseCell = cells[_key(pass.mode, dataset, base.name)];
        if (cell == null || baseCell == null) continue;
        // Small documents can leave no trace in memory at all.
        if (cell.estimate.draws.any((d) => d <= 0) ||
            baseCell.estimate.draws.any((d) => d <= 0)) {
          continue;
        }
        final ratio = Ratio(cell.estimate, baseCell.estimate);
        if (dataset.startsWith('size-')) bySize[cell.bytes] = ratio;
        final isSameCode =
            arm.strategy == base.strategy && arm.logSteps == base.logSteps;
        if (isSameCode && pass.mode == Mode.latency) {
          noise.add(ratio.largestDifference);
        }
        comparisons.add({
          'mode': pass.mode.name,
          'dataset': dataset,
          'arm': arm.name,
          'against': base.name,
          'ratio': ratio.value,
          'interval': ratio.interval.toJson(),
          'meaningful': ratio.differsBy(_meaningful),
        });
      }
      for (final crossover in findCrossovers(bySize, threshold: _meaningful)) {
        crossovers.add({
          'mode': pass.mode.name,
          'arm': arm.name,
          'against': base.name,
          'bytes': crossover.value.round(),
          'interval': [
            for (final bound in crossover.interval.toJson()) bound.round(),
          ],
          'shareOfDraws': crossover.share,
          'confirmed': crossover.confirmed,
        });
      }
    }
  }

  final noiseFloor = noise.isEmpty
      ? (calibration?['noiseFloor'] as num?)?.toDouble()
      : noise.reduce(max);
  return {
    'schemaVersion': schemaVersion,
    'runId': run.manifest['runId'],
    'exploratory': !run.isClean,
    'device': run.manifest['device'],
    'flags': run.flags,
    'noiseFloor': noiseFloor,
    'cells': [for (final cell in cells.values) cell.toJson()],
    'comparisons': comparisons,
    'crossovers': crossovers,
    if (baseline != null)
      'regressions': _findRegressions(
        run,
        cells,
        _Run.load(baseline),
        random,
        noiseFloor,
      ),
  };
}

String _key(Mode mode, String dataset, String arm) =>
    '${mode.name}/$dataset/$arm';

/// The values of one launch: nanoseconds for one document, or bytes.
List<double> _samples(_Record record) {
  switch (Mode.values.byName(record['mode'] as String)) {
    case Mode.latency:
      final batch = record['batch'] as int;
      return [for (final ns in _windowSamples(record)) ns / batch];
    case Mode.blocking:
      final idle = record['idleNs'] as int;
      return [
        for (final ns in _windowSamples(record)) max(0, ns - idle).toDouble(),
      ];
    case Mode.memory:
      return [_rise(record['process'] as _Record)];
    case Mode.native:
      return [_rise(record['rust'] as _Record)];
    case Mode.prepare:
      throw const FormatException('A prepare job has no samples');
  }
}

Iterable<int> _windowSamples(_Record record) => [
  for (final window in record['windows'] as List<dynamic>)
    ...((window as _Record)['samplesNs'] as List<dynamic>).cast<int>(),
];

double _rise(_Record memory) {
  final before = memory['before'] as _Record;
  final after = memory['after'] as _Record;
  return ((after['peak'] as int) - (before['current'] as int)).toDouble();
}

/// Raw files that passed every check.
class _Run {
  _Run._(this.manifest, this.records, this.flags)
    : experiment = Experiment(manifest['experiment'] as _Record);

  factory _Run.load(Directory folder) {
    final manifest = _json(File('${folder.path}/manifest.json'));
    void check(bool condition, String problem) {
      if (!condition) throw FormatException('${folder.path}: $problem');
    }

    check(
      manifest['schemaVersion'] == schemaVersion,
      'schema version ${manifest['schemaVersion']} is unknown',
    );
    check(manifest['status'] == 'complete', 'the run is not complete');
    final files = manifest['files'] as _Record;
    for (final MapEntry(key: name, value: hash) in files.entries) {
      final file = File('${folder.path}/$name');
      check(file.existsSync(), '$name is missing');
      check(
        '${sha256.convert(file.readAsBytesSync())}' == hash,
        '$name was changed after the run',
      );
    }

    final commit = (manifest['build'] as _Record)['commit'];
    final records = <_Record>[];
    for (final mode in Mode.values) {
      if (!files.containsKey('${mode.name}.ndjson')) continue;
      records.addAll(_lines(File('${folder.path}/${mode.name}.ndjson')));
    }
    check(records.isNotEmpty, 'there are no results');
    final flags = <String>[
      if (manifest['failures'] != 0) '${manifest['failures']} launches failed',
    ];
    for (final record in records) {
      final launch = 'launch ${record['launch']}';
      check(
        record['schemaVersion'] == schemaVersion,
        '$launch has an unknown schema version',
      );
      check(record['release'] == true, '$launch is not a release build');
      check(record['commit'] == commit, '$launch is from another build');
      check(
        record['runId'] == manifest['runId'],
        '$launch is from another run',
      );
    }
    final launches = _lines(File('${folder.path}/launches.ndjson'));
    for (final record in [...records, ...launches]) {
      final before = record['before'] as _Record;
      final after = record['after'] as _Record;
      final launch = 'launch ${record['launch']}';
      if (before['thermal'] != after['thermal']) {
        flags.add('$launch: heat changed');
      }
      if (before['lowPower'] == 1) flags.add('$launch: saving power');
    }
    return _Run._(manifest, records, flags);
  }

  final _Record manifest;
  final List<_Record> records;
  final List<String> flags;
  final Experiment experiment;

  bool get isClean => (manifest['build'] as _Record)['cleanTree'] == true;

  Map<String, _Cell> estimateCells(SplitMix64 random) {
    final cells = <String, _Cell>{};
    for (final record in records) {
      (cells[_Cell.keyOf(record)] ??= _Cell(record)).records.add(record);
    }
    for (final cell in cells.values) {
      cell.estimate = Estimate([
        for (final record in cell.records) _samples(record),
      ], random);
    }
    return cells;
  }

  static _Record _json(File file) =>
      jsonDecode(file.readAsStringSync()) as _Record;

  static List<_Record> _lines(File file) => [
    for (final line in const LineSplitter().convert(file.readAsStringSync()))
      jsonDecode(line) as _Record,
  ];
}

/// All launches that measured the same thing.
class _Cell {
  _Cell(_Record first)
    : key = keyOf(first),
      mode = Mode.values.byName(first['mode'] as String),
      bytes = first['bytes'] as int;

  static String keyOf(_Record record) =>
      '${record['mode']}/${record['dataset']}/${record['arm']}';

  final String key;
  final Mode mode;
  final int bytes;
  final records = <_Record>[];
  late final Estimate estimate;

  Map<String, Object?> toJson() {
    final launches = [for (final record in records) _samples(record)..sort()];
    double across(double Function(List<double> samples) of) =>
        median(launches.map(of));
    return {
      'cell': key,
      'bytes': bytes,
      'launches': launches.length,
      'samples': launches.fold<int>(0, (sum, samples) => sum + samples.length),
      'median': estimate.value,
      'interval': estimate.interval.toJson(),
      if (mode == Mode.latency) ...{
        'p95': across((samples) => quantile(samples, 0.95)),
        'batch': median(records.map((r) => (r['batch'] as int).toDouble())),
        'megabytesPerSecond': median(records.map(_throughput)),
        'stages': _stages(),
      },
      if (mode == Mode.blocking) ...{
        'p95': across((samples) => quantile(samples, 0.95)),
        'missedFrames': {
          for (final MapEntry(key: name, value: limit) in _framesNs.entries)
            name: across(
              (samples) =>
                  samples.where((ns) => ns > limit).length / samples.length,
            ),
        },
      },
      if (mode == Mode.memory)
        // iOS keeps the peak since launch. If it did not move, the document
        // needed less than starting the app did.
        'hiddenByLaunchPeak': records.any((record) {
          final process = record['process'] as _Record;
          return record['peakWasReset'] == false &&
              (process['before'] as _Record)['peak'] ==
                  (process['after'] as _Record)['peak'];
        }),
    };
  }

  double _throughput(_Record record) {
    var elapsed = 0;
    for (final window in record['windows'] as List<dynamic>) {
      elapsed += (window as _Record)['elapsedNs'] as int;
    }
    final documents = _windowSamples(record).length * (record['batch'] as int);
    return documents * bytes / (1024 * 1024) / (elapsed / 1e9);
  }

  /// Nanoseconds in each stage of one document, and the share of the total
  /// time that all stages explain.
  Map<String, double> _stages() {
    final totals = <String, List<double>>{};
    for (final record in records) {
      final stages = record['stages'] as _Record;
      final batch = record['batch'] as int;
      final sums = {
        for (final MapEntry(:key, :value) in stages.entries)
          key: (value as List<dynamic>).cast<int>().fold<int>(
            0,
            (a, b) => a + b,
          ),
      };
      final count = (stages['totalNs'] as List<dynamic>).length * batch;
      final total = sums.remove('totalNs')!;
      for (final MapEntry(:key, :value) in sums.entries) {
        (totals[key] ??= []).add(value / count);
      }
      (totals['explained'] ??= []).add(
        sums.values.fold<int>(0, (a, b) => a + b) / total,
      );
    }
    return totals.map((name, values) => MapEntry(name, median(values)));
  }
}

/// Latencies that are certainly worse than in [baseline], by more than the
/// noise.
List<Map<String, Object?>> _findRegressions(
  _Run run,
  Map<String, _Cell> cells,
  _Run baseline,
  SplitMix64 random,
  double? noiseFloor,
) {
  if (noiseFloor == null) {
    throw const FormatException(
      'Regressions need the noise floor of a calibration run',
    );
  }
  String modelOf(_Run run) =>
      (run.manifest['device'] as _Record)['model'] as String;
  if (modelOf(run) != modelOf(baseline)) {
    throw const FormatException('The baseline is from another phone');
  }
  final regressions = <Map<String, Object?>>[];
  for (final old in baseline.estimateCells(random).values) {
    final cell = cells[old.key];
    if (cell == null || cell.mode != Mode.latency) continue;
    final ratio = Ratio(cell.estimate, old.estimate);
    if (ratio.value > 1 && ratio.differsBy(max(_regression, noiseFloor))) {
      regressions.add({
        'cell': cell.key,
        'against': baseline.manifest['runId'],
        'ratio': ratio.value,
        'interval': ratio.interval.toJson(),
      });
    }
  }
  return regressions;
}
