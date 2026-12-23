import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../runs/document.dart';
import '../../../runs/quick_run.dart';
import '../../../runs/strategy.dart';
import '../../../strategies/stages.dart';
import '../../bench/measurement.dart';
import '../../bench/scenes/file_cursor.dart';
import '../../bench/stage_section/stage_section.dart';
import '../../bench/strategy_times/strategy_times.dart';
import '../../bench/wording.dart';

enum BenchTab {
  run('Run'),
  results('Results'),
  layers('Layers'),
  file('File'),
  history('History');

  const BenchTab(this.label);

  final String label;
}

enum RunPhase {
  idle,

  /// Decoding for real. Nothing may be drawn.
  measuring,

  /// Showing the measured times, first one decode in slow motion.
  slowReplay,
  fastReplay,
}

/// Everything the person chose and measured. Results last until the app closes.
class BenchModel extends ChangeNotifier {
  BenchModel() {
    _loadDocument();
  }

  static const _slowSeconds = 4.6;
  static const _readingsPerSecond = 9.0;

  BenchTab _tab = BenchTab.run;
  int _size = 5;
  Strategy _strategy = Strategy.rust;
  Measurement _measurement = Measurement.total;
  SelectedStage _stage = (strategy: Strategy.rust, index: 1);
  double _layer = 0;
  FileCursor _cursor = const FileCursor();
  int _experiment = 1;

  Document? _document;
  final _runs = <int, QuickRun>{};
  RunPhase _phase = RunPhase.idle;
  bool _isCancelled = false;
  String? _failure;

  /// 0 to 1 during the slow replay.
  double _progress = 1;
  double _shownReadings = 0;

  BenchTab get tab => _tab;
  int get size => _size;
  Strategy get strategy => _strategy;
  Measurement get measurement => _measurement;
  SelectedStage get stage => _stage;
  double get layer => _layer;
  FileCursor get cursor => _cursor;
  int get experiment => _experiment;

  /// The document of the chosen size, or null while it is being made.
  Document? get document => _document;
  Map<int, QuickRun> get runs => _runs;
  RunPhase get phase => _phase;
  bool get isRunning => _phase != RunPhase.idle;
  bool get isReplaying =>
      _phase == RunPhase.slowReplay || _phase == RunPhase.fastReplay;
  String? get failure => _failure;

  /// The run of the chosen size, once its numbers may be shown.
  QuickRun? get run => _phase == RunPhase.measuring ? null : _runs[_size];

  /// How many readings the replay has reached.
  int get shownReadings => switch (_phase) {
    RunPhase.measuring || RunPhase.slowReplay => 0,
    RunPhase.fastReplay => _shownReadings.floor(),
    RunPhase.idle => run?.readings.length ?? 0,
  };

  void selectTab(BenchTab value) => _set(() => _tab = value);
  void selectStrategy(Strategy value) => _set(() => _strategy = value);
  void selectMeasurement(Measurement value) => _set(() => _measurement = value);
  void selectExperiment(int value) => _set(() => _experiment = value);
  void turnLayers(double value) => _set(() => _layer = value);
  void moveCursor(FileCursor value) => _set(() => _cursor = value);

  void selectStage(SelectedStage value) => _set(() {
    _strategy = value.strategy;
    _stage = value;
  });

  /// [selectSize], or null while a run is going on.
  ValueChanged<int>? get sizeChanged => isRunning ? null : selectSize;

  void selectSize(int value) {
    if (value == _size || isRunning) return;
    _set(() {
      _size = value;
      _document = null;
      _cursor = FileCursor(place: _cursor.place);
    });
    _loadDocument();
  }

  Future<void> _loadDocument() async {
    final size = _size;
    try {
      final document = await Document.load(documentSizes[size].id);
      if (size == _size) _set(() => _document = document);
    } catch (error) {
      if (size == _size) _set(() => _failure = 'No document: $error');
    }
  }

  /// Measures the chosen document. [drawn] completes when the screen is still.
  Future<void> startRun(Future<void> Function() drawn) async {
    final document = _document;
    if (isRunning || document == null) return;
    final size = _size;
    _isCancelled = false;
    _set(() {
      _phase = RunPhase.measuring;
      _failure = null;
    });
    await drawn();
    try {
      final run = await QuickRun.measure(
        document.bytes,
        isCancelled: () => _isCancelled,
      );
      _set(() {
        if (run != null) _runs[size] = run;
        _phase = run == null ? RunPhase.idle : RunPhase.slowReplay;
        _progress = 0;
        _shownReadings = 0;
      });
    } catch (error) {
      _set(() {
        _phase = RunPhase.idle;
        _failure = 'The run failed: $error';
      });
    }
  }

  /// Ends a measurement without a result, or skips to the end of a replay.
  void stopRun() {
    _isCancelled = true;
    if (isReplaying) _set(() => _phase = RunPhase.idle);
  }

  /// Moves the replay on. Returns the readings that it passed.
  List<Reading> advance(double seconds) {
    final run = this.run;
    if (run == null || !isReplaying) return const [];
    if (_phase == RunPhase.slowReplay) {
      _set(() {
        _progress += seconds / _slowSeconds;
        if (_progress >= 1) _phase = RunPhase.fastReplay;
      });
      return const [];
    }
    final before = _shownReadings.floor();
    _set(() {
      _shownReadings += seconds * _readingsPerSecond;
      if (_shownReadings >= run.readings.length) _phase = RunPhase.idle;
    });
    final after = _shownReadings.floor().clamp(0, run.readings.length);
    return run.readings.sublist(before, after);
  }

  /// Where [strategy] is in the slow replay: the time, the running stage, and
  /// how much of its objects the main isolate has. Null when there is no run.
  ({double time, Stage? stage, double filled})? progressOf(Strategy strategy) {
    final run = this.run;
    if (run == null) return null;
    final total = run.stageTotal(strategy);
    if (_phase != RunPhase.slowReplay) {
      return (time: run.total(strategy), stage: null, filled: 1);
    }
    final now = _progress * longestTime;
    var start = 0.0;
    var filled = 0.0;
    Stage? running;
    for (final stage in run.stages(strategy)) {
      if (stage.stage == strategy.delivery) {
        filled = stage.time == 0
            ? (now >= start ? 1 : 0)
            : ((now - start) / stage.time).clamp(0, 1);
      }
      if (now >= start && now < start + stage.time) running = stage.stage;
      start += stage.time;
    }
    return (time: now < total ? now : total, stage: running, filled: filled);
  }

  /// The time of each strategy, or the time that the slow replay has reached.
  Map<Strategy, StrategyTime> get times => {
    for (final strategy in Strategy.values)
      if (progressOf(strategy) case final progress?)
        strategy: (
          time: progress.time,
          caption: progress.stage?.label ?? 'Ready',
        ),
  };

  double get longestTime {
    final run = this.run;
    if (run == null) return 1;
    return Strategy.values
        .map(_phase == RunPhase.slowReplay ? run.stageTotal : run.total)
        .reduce(max);
  }

  void _set(VoidCallback change) {
    change();
    notifyListeners();
  }
}
