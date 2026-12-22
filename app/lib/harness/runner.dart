import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:json_bench_data/schema.dart';

import '../native/bindings.dart';
import '../strategies/dart_sync.dart';
import '../strategies/dart_worker.dart';
import '../strategies/rust_ffi.dart';
import '../strategies/stages.dart';
import 'config.dart';
import 'events.dart';
import 'probes.dart';
import 'writer.dart';

const _millisecond = 1000 * 1000;

// Warm-up ends when both limits are reached.
const _warmUpNs = 500 * _millisecond;
const _warmUpCount = 10;

// A window ends when both limits are reached. Five windows give at least two
// seconds and 30 samples.
const _windows = 5;
const _windowNs = 400 * _millisecond;
const _windowSamples = 6;
const _windowCapacity = 4096;

// Shorter operations are timed in batches.
const _batchBelowNs = 100 * 1000;
const _batchTargetNs = 200 * 1000;

/// Runs one job and saves its result. [spec] and [lock] are the contents of the
/// dataset files in `bench/`.
Future<void> runJob(
  Job job,
  EventLog log, {
  required String spec,
  required String lock,
}) async {
  final storage = Storage(job);
  final locked = jsonDecode(lock) as Map<String, dynamic>;
  final hash =
      (locked[job.dataset] as Map<String, dynamic>)['sha256'] as String;
  if (job.mode == Mode.prepare) {
    storage.prepareDocument(spec: spec, hash: hash);
    return;
  }

  final countsAllocations = readMemory().rust != null;
  if (countsAllocations != (job.mode == Mode.native)) {
    throw StateError('Wrong build for ${job.mode.name}');
  }
  final conditions = _conditions();
  log.step('started', conditions);
  final bytes = storage.readDocument(hash: hash);
  final subject = await _Subject.start(job.strategy, bytes);
  log.step('loaded', {'bytes': bytes.length});

  final measured = switch (job.mode) {
    Mode.latency => await _measureLatency(subject, log),
    Mode.blocking => await _measureBlocking(subject, log),
    _ => await _measureMemory(subject, log),
  };
  await subject.close();
  storage.saveResult({
    'schemaVersion': schemaVersion,
    ...job.toJson()..remove('folder'),
    'commit': buildCommit,
    'release': isReleaseBuild,
    'bytes': bytes.length,
    'before': conditions,
    'after': _conditions(),
    ...measured,
  });
}

Map<String, Object> _conditions() => {
  'thermal': thermalState(),
  'lowPower': lowPowerMode(),
};

/// Samples hold the time of a whole batch. Their clock is read only at the
/// start and the end.
Future<Map<String, Object>> _measureLatency(
  _Subject subject,
  EventLog log,
) async {
  final operationNs = await _warmUp(() => subject.time(1));
  final batch = operationNs < _batchBelowNs
      ? (_batchTargetNs / operationNs).ceil()
      : 1;
  log.step('warm', {'operationNs': operationNs, 'batch': batch});
  final windows = await _sampleWindows(() => subject.time(batch), log, batch);

  // Stages have a window of their own, because reading the clock between them
  // would be part of the samples above.
  final totals = <int>[];
  final stages = <Int64List>[];
  await _sampleWindow((_) async {
    final (total, times) = await subject.timeStages(batch);
    totals.add(total);
    stages.add(times);
  });
  final used = Stage.values.where((s) => stages.any((t) => t[s.index] > 0));
  final result = {
    'batch': batch,
    'clockNs': _clockCost(),
    'windows': windows,
    'stages': {
      'totalNs': totals,
      for (final stage in used)
        stage.name: [for (final times in stages) times[stage.index]],
    },
  };
  log.step('stages', {
    'share': {
      for (final stage in used)
        stage.name:
            (100 *
                    stages.fold(0, (sum, times) => sum + times[stage.index]) /
                    totals.fold(0, (sum, total) => sum + total))
                .round(),
    },
  });
  return result;
}

Future<Map<String, Object>> _measureBlocking(
  _Subject subject,
  EventLog log,
) async {
  final heartbeat = Heartbeat()..start();
  Future<int> longestGap(Future<void> Function()? work) async {
    heartbeat.reset();
    await work?.call();
    return heartbeat.takeLongest();
  }

  // The same steps without a document show what the heartbeat itself costs.
  final idle = [for (var i = 0; i < 1000; i++) await longestGap(null)]..sort();
  await _warmUp(() => longestGap(subject.run));
  await heartbeat.pause();
  log.step('warm', {'idleNs': idle[idle.length ~/ 2]});
  final windows = await _sampleWindows(
    () => longestGap(subject.run),
    log,
    1,
    before: heartbeat.start,
    after: heartbeat.pause,
  );
  heartbeat.close();
  return {'batch': 1, 'idleNs': idle[idle.length ~/ 2], 'windows': windows};
}

/// Decodes once, because a second document would raise the peak with garbage
/// left by the first.
Future<Map<String, Object>> _measureMemory(
  _Subject subject,
  EventLog log,
) async {
  // Lets the app finish starting before the baseline is read.
  await Future<void>.delayed(const Duration(seconds: 1));
  final wasReset = resetMemoryPeaks();
  final before = readMemory();
  await subject.run();
  final after = readMemory();
  log.step('decoded');
  Map<String, int> json(Memory memory) => {
    'current': memory.current,
    'peak': memory.peak,
  };
  return {
    'peakWasReset': wasReset,
    'process': {'before': json(before.process), 'after': json(after.process)},
    if (before.rust != null)
      'rust': {'before': json(before.rust!), 'after': json(after.rust!)},
  };
}

/// Returns the typical time of the last half of the warm-up.
Future<int> _warmUp(Future<int> Function() run) async {
  final times = <int>[];
  final start = nowNs();
  while (times.length < _warmUpCount || nowNs() - start < _warmUpNs) {
    times.add(await run());
  }
  return _median(times.sublist(times.length ~/ 2));
}

Future<List<Map<String, Object>>> _sampleWindows(
  Future<int> Function() sample,
  EventLog log,
  int batch, {
  void Function()? before,
  Future<void> Function()? after,
}) async {
  final windows = <Map<String, Object>>[];
  // Reserved now, so that storing a sample never allocates.
  final buffers = [
    for (var i = 0; i < _windows; i++) Int64List(_windowCapacity),
  ];
  for (final (index, buffer) in buffers.indexed) {
    before?.call();
    final (count, elapsed) = await _sampleWindow((i) async {
      buffer[i] = await sample();
    });
    await after?.call();
    final samples = Int64List.sublistView(buffer, 0, count);
    windows.add({'elapsedNs': elapsed, 'samplesNs': samples});
    log.step('window', {
      'number': index + 1,
      'of': _windows,
      'samples': count,
      'medianNs': _median(samples) ~/ batch,
    });
  }
  return windows;
}

Future<(int count, int elapsedNs)> _sampleWindow(
  Future<void> Function(int index) sample,
) async {
  // A turn of the event loop lets waiting system work finish first.
  await Future<void>.delayed(Duration.zero);
  final start = nowNs();
  var count = 0;
  var elapsed = 0;
  while (count < _windowCapacity &&
      (count < _windowSamples || elapsed < _windowNs)) {
    await sample(count++);
    elapsed = nowNs() - start;
  }
  return (count, elapsed);
}

int _median(List<int> values) =>
    ([...values]..sort())[(values.length - 1) ~/ 2];

/// The typical time between two readings of the clock.
int _clockCost() {
  const reads = 10000;
  final start = nowNs();
  for (var i = 1; i < reads; i++) {
    nowNs();
  }
  return (nowNs() - start) ~/ reads;
}

/// A strategy together with the document it decodes.
sealed class _Subject {
  _Subject(this.bytes);

  static Future<_Subject> start(
    String strategy,
    Uint8List bytes,
  ) async => switch (strategy) {
    'dart_sync' => _MainIsolate(bytes, decodeWithDart),
    'rust_ffi' => _MainIsolate(bytes, decodeWithRust),
    'dart_worker' => _Worker(bytes, await DecodeWorker.start(decodeWithDart)),
    'rust_worker' => _Worker(bytes, await DecodeWorker.start(decodeWithRust)),
    _ => throw ArgumentError.value(strategy, 'strategy'),
  };

  final Uint8List bytes;

  /// Holds the last result, so it stays reachable until the clock has stopped.
  Object? _result;

  /// Decodes the document [batch] times and returns the time this took.
  Future<int> time(int batch);

  /// Decodes the document [batch] times and returns the total time and the
  /// time in each stage.
  Future<(int, Int64List)> timeStages(int batch);

  /// Decodes the document once.
  Future<void> run() => time(1);

  Future<void> close() async {}

  /// Uses the result after the clock has stopped, so the compiler cannot skip
  /// the work that made it.
  void _check() {
    if ((_result! as List<dynamic>).isEmpty) throw StateError('No records');
    _result = null;
  }
}

class _MainIsolate extends _Subject {
  _MainIsolate(super.bytes, this._decode);

  final Decoder _decode;

  @override
  Future<int> time(int batch) async {
    final start = nowNs();
    for (var i = 0; i < batch; i++) {
      _result = _decode(bytes);
    }
    final elapsed = nowNs() - start;
    _check();
    return elapsed;
  }

  @override
  Future<(int, Int64List)> timeStages(int batch) async {
    final stages = Stages();
    final start = nowNs();
    for (var i = 0; i < batch; i++) {
      _result = _decode(bytes, stages);
    }
    final elapsed = nowNs() - start;
    _check();
    return (elapsed, stages.times);
  }
}

class _Worker extends _Subject {
  _Worker(super.bytes, this._worker);

  final DecodeWorker _worker;

  @override
  Future<int> time(int batch) async {
    final start = nowNs();
    for (var i = 0; i < batch; i++) {
      _result = await _worker.decode(bytes);
    }
    final elapsed = nowNs() - start;
    _check();
    return elapsed;
  }

  @override
  Future<(int, Int64List)> timeStages(int batch) async {
    final stages = Stages();
    var elapsed = 0;
    for (var i = 0; i < batch; i++) {
      final start = nowNs();
      _result = await _worker.decode(bytes, stages);
      elapsed += stages.finishedAt! - start;
    }
    _check();
    return (elapsed, stages.times);
  }

  @override
  Future<void> close() => _worker.close();
}
