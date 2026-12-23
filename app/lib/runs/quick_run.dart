import 'dart:math';
import 'dart:typed_data';

import 'package:json_bench_data/statistics.dart';

import '../harness/probes.dart';
import '../native/bindings.dart';
import '../strategies/dart_sync.dart';
import '../strategies/dart_worker.dart';
import '../strategies/rust_ffi.dart';
import '../strategies/stages.dart';
import 'strategy.dart';

/// One decode of one document. Times are in milliseconds.
typedef Reading = ({Strategy strategy, double total, double freeze, int heat});

/// The time that one stage takes, and whether the main isolate waits for it.
typedef StageTime = ({Stage stage, double time, bool isBusy});

/// The middle of some values, and where that middle most likely lies.
typedef Middle = ({double median, double low, double high});

/// What the open app measured about one document.
///
/// These numbers come from a busy app that measured everything in one process.
/// They show how decoding works, and are never used as a finding.
class QuickRun {
  QuickRun._(this.bytes, this.readings, this._stages);

  final int bytes;

  /// In the order in which they were taken.
  final List<Reading> readings;

  final Map<Strategy, List<StageTime>> _stages;

  int get rounds => readings.length ~/ Strategy.values.length;

  List<double> totals(Strategy strategy) => [
    for (final reading in readings)
      if (reading.strategy == strategy) reading.total,
  ];

  double total(Strategy strategy) => median(totals(strategy));

  double freeze(Strategy strategy) => median([
    for (final reading in readings)
      if (reading.strategy == strategy) reading.freeze,
  ]);

  int missedFrames(Strategy strategy, double frame) =>
      freeze(strategy) ~/ frame;

  /// Megabytes a second.
  double throughput(Strategy strategy) =>
      bytes / (1 << 20) / (total(strategy) / 1000);

  List<StageTime> stages(Strategy strategy) => _stages[strategy]!;

  /// The time of all stages. It differs a little from [total], because stages
  /// are measured in decodes of their own.
  double stageTotal(Strategy strategy) =>
      stages(strategy).fold(0, (sum, stage) => sum + stage.time);

  /// Decoding without copies between isolates or into native memory.
  double decoding(Strategy strategy) =>
      stages(strategy)
          .where((stage) => _decodingStages.contains(stage.stage))
          .fold(0, (sum, stage) => sum + stage.time);

  static const _decodingStages = {
    Stage.utf8,
    Stage.json,
    Stage.parse,
    Stage.encode,
    Stage.dropTree,
    Stage.build,
  };

  /// The median and its 95% interval, from the order of the values alone.
  static Middle middleOf(List<double> values) {
    final sorted = [...values]..sort();
    final reach = 0.98 * sqrt(sorted.length);
    double at(double place) =>
        sorted[place.round().clamp(0, sorted.length - 1)];
    return (
      median: median(sorted),
      low: at(sorted.length / 2 - reach),
      high: at(sorted.length / 2 + reach - 1),
    );
  }

  /// Decodes [bytes] with every strategy in turn. The caller must not draw
  /// anything until this is done.
  ///
  /// Returns null when [isCancelled] became true.
  static Future<QuickRun?> measure(
    Uint8List bytes, {
    required bool Function() isCancelled,
  }) async {
    final worker = await DecodeWorker.start(decodeWithDart);
    final heartbeat = Heartbeat();
    Future<Object?> decode(Strategy strategy, [Stages? stages]) async =>
        switch (strategy) {
          Strategy.dart => decodeWithDart(bytes, stages),
          Strategy.worker => await worker.decode(bytes, stages),
          Strategy.rust => decodeWithRust(bytes, stages),
        };
    try {
      for (final strategy in Strategy.values) {
        await _repeat(_warmUp, (_) => decode(strategy));
        if (isCancelled()) return null;
      }
      final readings = <Reading>[];
      await _repeat(_rounds, (round) async {
        // Another strategy goes first in every round.
        for (var i = 0; i < Strategy.values.length; i++) {
          final strategy = Strategy.values[(i + round) % 3];
          if (isCancelled()) return;
          readings.add(
            await _read(strategy, () => decode(strategy), heartbeat),
          );
        }
      });
      if (isCancelled()) return null;
      final stages = {
        for (final strategy in Strategy.values)
          strategy: await _readStages(
            strategy,
            (stages) => decode(strategy, stages),
          ),
      };
      return QuickRun._(bytes.length, readings, stages);
    } finally {
      heartbeat.close();
      await worker.close();
    }
  }

  // Large documents take seconds on a slow phone, so time limits the repeats.
  static const _warmUp = (least: 2, most: 10, budgetNs: 500 * 1000 * 1000);
  static const _rounds = (least: 3, most: 30, budgetNs: 6 * 1000 * 1000 * 1000);
  static const _stageRounds = (least: 1, most: 5, budgetNs: 1000 * 1000 * 1000);

  static Future<void> _repeat(
    ({int least, int most, int budgetNs}) limit,
    Future<void> Function(int round) action,
  ) async {
    final start = nowNs();
    for (var i = 0; i < limit.most; i++) {
      if (i >= limit.least && nowNs() - start > limit.budgetNs) return;
      await _pause();
      await action(i);
    }
  }

  static Future<Reading> _read(
    Strategy strategy,
    Future<Object?> Function() decode,
    Heartbeat heartbeat,
  ) async {
    await _pause();
    final start = nowNs();
    final result = await decode();
    final total = nowNs() - start;
    _check(result);
    // A second decode, because the heartbeat takes time from the first.
    await _pause();
    heartbeat
      ..start()
      ..reset();
    _check(await decode());
    final freeze = await heartbeat.takeLongest();
    await heartbeat.pause();
    return (
      strategy: strategy,
      total: total / 1e6,
      freeze: freeze / 1e6,
      heat: thermalState(),
    );
  }

  static Future<List<StageTime>> _readStages(
    Strategy strategy,
    Future<Object?> Function(Stages stages) decode,
  ) async {
    final rounds = <Int64List>[];
    await _repeat(_stageRounds, (_) async {
      final stages = Stages();
      _check(await decode(stages));
      rounds.add(stages.times);
    });
    return [
      for (final stage in _order[strategy]!)
        (
          stage: stage,
          time: median([for (final times in rounds) times[stage.index] / 1e6]),
          isBusy: strategy.mainStages.contains(stage),
        ),
    ];
  }

  /// The stages of each strategy in the order in which they happen.
  static const _order = {
    Strategy.dart: [Stage.utf8, Stage.json],
    Strategy.worker: [
      Stage.send,
      Stage.queue,
      Stage.utf8,
      Stage.json,
      Stage.copyBack,
      Stage.receive,
    ],
    Strategy.rust: [
      Stage.copyIn,
      Stage.parse,
      Stage.encode,
      Stage.dropTree,
      Stage.build,
      Stage.free,
    ],
  };

  /// Lets waiting work finish, so that it does not end up in a reading.
  static Future<void> _pause() => Future.delayed(Duration.zero);

  /// Uses the result after the clock has stopped, so that the compiler cannot
  /// skip the work that made it.
  static void _check(Object? result) {
    if ((result! as List<dynamic>).isEmpty) throw StateError('No records');
  }
}
