import 'dart:math';
import 'dart:ui';

import '../../../runs/document.dart';
import '../../../runs/quick_run.dart';
import '../../../runs/strategy.dart';
import '../../system/foundations/scene/scene_box.dart';
import '../../system/foundations/tokens/tokens.dart';
import '../measurement.dart';
import '../strategy_series.dart';
import 'blocks.dart';
import 'field_scene.dart';

enum RunLayer {
  file('File'),
  time('Time'),
  stages('Stages'),
  freezes('Freezes'),
  memory('Memory'),
  heat('Heat');

  const RunLayer(this.label);

  final String label;
}

/// One run as six stacked layers, which a dial lifts apart.
class LayerScene {
  LayerScene({
    required this.document,
    required this.runs,
    required this.size,
    required this.strategy,
    required this.frame,
    required this.place,
  });

  final Document? document;
  final Map<int, QuickRun> runs;
  final int size;
  final Strategy strategy;
  final double frame;

  /// 0 shows all layers. From 1 on, it is the number of the lifted layer.
  final double place;

  static const _slab = 0.22;
  static const _bottom = 0.1;

  double get _spread => place.clamp(0, 1);
  double get gap => 0.98 + (2.7 - 0.98) * _spread;

  RunLayer? get selected =>
      place < 0.5 ? null : RunLayer.values[place.round() - 1];

  /// The boxes of each layer, from the bottom up.
  Map<RunLayer, List<SceneBox>> boxes() => {
    for (final layer in RunLayer.values) layer: _layer(layer),
  };

  List<SceneBox> _layer(RunLayer layer) {
    final y = _bottom + layer.index * gap;
    final selected = this.selected;
    final isDim = selected != null && selected != layer;
    // Layers above the chosen one would hide it.
    final opacity = !isDim
        ? 1.0
        : layer.index > selected.index
        ? 0.05
        : 0.3;
    final squeeze = 0.36 + 0.64 * _spread;
    return [
      SceneBox(
        x: Station.layers,
        y: y,
        z: 0,
        width: 6.2,
        height: _slab,
        depth: 6.2,
        color: Tone.sheet.color,
        opacity: opacity,
        tag: layer,
      ),
      for (final bar in _bars(layer))
        SceneBox(
          x: Station.layers + bar.x,
          y: y + _slab,
          z: bar.z,
          width: bar.width,
          height: bar.height * squeeze,
          depth: bar.depth,
          color: bar.color,
          opacity: isDim ? opacity * 0.7 : 1,
          tier: 1,
          on: 0,
          tag: layer,
        ),
    ];
  }

  Iterable<_Bar> _bars(RunLayer layer) {
    final run = runs[size];
    return switch (layer) {
      RunLayer.file => _fileBars(),
      RunLayer.time => _timeBars(),
      RunLayer.stages when run != null => _stageBars(run),
      RunLayer.freezes when run != null => _freezeBars(run),
      RunLayer.heat when run != null => _heatBars(run),
      _ => const [],
    };
  }

  Iterable<_Bar> _fileBars() sync* {
    final document = this.document;
    if (document == null) return;
    final count = min(100, document.length);
    for (var i = 0; i < count; i++) {
      final value = document[i * document.length ~/ count];
      yield (
        x: -2.52 + i % 10 * 0.56,
        z: -2.52 + i ~/ 10 * 0.56,
        width: 0.48,
        depth: 0.48,
        height: valueHeight(value, rate: 0.034),
        color: valueColor(strategy.tone.color, value.kind),
      );
    }
  }

  Iterable<_Bar> _timeBars() sync* {
    final scale = HeightScale(Measurement.total, [
      for (final run in runs.values)
        for (final strategy in Strategy.values) run.total(strategy),
    ]);
    for (var i = 0; i < documentSizes.length; i++) {
      for (final strategy in Strategy.values) {
        final value = runs[i]?.total(strategy);
        final color = strategy.tone.color;
        yield (
          x: -2.45 + i * 0.7,
          z: (strategy.index - 1) * 1.7,
          width: 0.54,
          depth: 1.2,
          height: scale.of(value) * 0.42,
          color: value == null
              ? emptyColor
              : i == size
              ? color
              : mix(color, Tone.sheet.color, 0.45),
        );
      }
    }
  }

  Iterable<_Bar> _stageBars(QuickRun run) sync* {
    final longest = Strategy.values.map(run.stageTotal).reduce(max);
    for (final strategy in Strategy.values) {
      var x = -2.7;
      for (final (index, stage) in run.stages(strategy).indexed) {
        final width = stage.time / longest * 5.4;
        yield (
          x: x + width / 2,
          z: (strategy.index - 1) * 1.75,
          width: max(0.03, width - 0.06),
          depth: 1.25,
          height: stage.isBusy ? 0.75 : 0.22,
          color: mix(
            strategy.tone.color,
            Tone.inkInverse.color,
            index.isOdd ? 0.2 : 0,
          ),
        );
        x += width;
      }
    }
  }

  Iterable<_Bar> _freezeBars(QuickRun run) sync* {
    const boxes = 14;
    for (final strategy in Strategy.values) {
      final missed = run.missedFrames(strategy, frame);
      for (var i = 0; i < boxes; i++) {
        final isMissed = i < missed;
        yield (
          x: -2.6 + i * 0.4,
          z: (strategy.index - 1) * 1.75,
          width: 0.32,
          depth: 1.2,
          height: isMissed ? 1.15 : 0.14,
          color: isMissed
              ? Tone.accent.color
              : mix(strategy.tone.color, Tone.sheet.color, 0.2),
        );
      }
    }
  }

  Iterable<_Bar> _heatBars(QuickRun run) sync* {
    const bars = 30;
    final count = min(bars, run.readings.length);
    for (var i = 0; i < count; i++) {
      final heat = run.readings[i * run.readings.length ~/ count].heat;
      final share = max(0, heat) / 3;
      yield (
        x: -2.68 + i * 0.185,
        z: 0,
        width: 0.15,
        depth: 4.6,
        height: 0.15 + share * 1.5,
        color: mix(Tone.sheet.color, Tone.accent.color, 0.3 + share * 0.7),
      );
    }
  }
}

typedef _Bar = ({
  double x,
  double z,
  double width,
  double depth,
  double height,
  Color color,
});
