import 'dart:math';

import '../../../runs/document.dart';
import '../../../runs/quick_run.dart';
import '../../../runs/strategy.dart';
import '../../system/foundations/scene/scene_box.dart';
import '../../system/foundations/tokens/tokens.dart';
import '../measurement.dart';
import '../strategy_series.dart';
import 'blocks.dart';

typedef FieldPlace = ({int size, Strategy strategy});

/// Turns values that differ a lot into heights that can be compared.
class HeightScale {
  HeightScale(this._measurement, Iterable<double> values)
    : _low = values.isEmpty ? 0 : log(max(values.reduce(min), 1e-6) * 0.6),
      _high = values.isEmpty ? 1 : log(max(values.reduce(max), 1e-6)),
      _most = values.isEmpty ? 1 : max(1, values.reduce(max));

  final Measurement _measurement;
  final double _low;
  final double _high;
  final double _most;

  static const none = 0.04;

  double of(double? value) {
    if (value == null || value <= 0) return none;
    if (_measurement == Measurement.missed) {
      return none + 3.6 * sqrt(value / _most);
    }
    return 0.12 + 4.1 * ((log(value) - _low) / (_high - _low)).clamp(0, 1);
  }
}

/// One bar for each size and strategy. An orange plane marks one frame.
class FieldScene {
  FieldScene({
    required this.runs,
    required this.measurement,
    required this.size,
    required this.frame,
  }) : _scale = HeightScale(measurement, [
         for (final run in runs.values)
           for (final strategy in Strategy.values)
             ?measurement.of(run, strategy, frame: frame),
       ]);

  final Map<int, QuickRun> runs;
  final Measurement measurement;
  final int size;
  final double frame;
  final HeightScale _scale;

  static const _x = Station.field;
  static const _floor = 0.16;

  static double _xOf(int size) => _x - 4.02 + size * 1.15;
  static double _zOf(Strategy strategy) => (strategy.index - 1) * 1.32;

  double? _value(int size, Strategy strategy) {
    final run = runs[size];
    return run == null ? null : measurement.of(run, strategy, frame: frame);
  }

  List<SceneBox> boxes() {
    final limit = measurement.isTime && runs.isNotEmpty
        ? _scale.of(frame)
        : double.infinity;
    final boxes = [
      SceneBox(
        x: _x,
        y: 0,
        z: 0,
        width: 9.4,
        height: _floor,
        depth: 4.4,
        color: Tone.sheet.color,
      ),
    ];
    // Bars are cut at the plane, so that it can pass through them.
    void addPart(int size, Strategy strategy, {required bool isUpper}) {
      final value = _value(size, strategy);
      final height = _scale.of(value);
      final color = switch (value) {
        null => emptyColor,
        _ when size == this.size => strategy.tone.color,
        _ => mix(strategy.tone.color, Tone.sheet.color, 0.42),
      };
      final cut = min(height, limit);
      boxes.add(
        SceneBox(
          x: _xOf(size),
          y: isUpper ? _floor + cut : _floor,
          z: _zOf(strategy),
          width: isUpper && height <= limit ? 0 : 0.82,
          height: isUpper ? height - cut : cut,
          depth: isUpper && height <= limit ? 0 : 0.92,
          color: color,
          tier: isUpper ? 3 : 1,
          on: isUpper ? boxes.length - _bars : 0,
          tag: (size: size, strategy: strategy),
        ),
      );
    }

    for (final isUpper in [false, true]) {
      for (var size = 0; size < documentSizes.length; size++) {
        for (final strategy in Strategy.values) {
          addPart(size, strategy, isUpper: isUpper);
        }
      }
    }
    final hasLimit = limit.isFinite;
    boxes.add(
      SceneBox(
        x: _x,
        y: hasLimit ? _floor + limit : 0,
        z: 0,
        width: hasLimit ? 9.6 : 0,
        height: 0.02,
        depth: hasLimit ? 4.6 : 0,
        color: Tone.accent.color,
        opacity: 0.34,
        tier: 2,
      ),
    );
    return boxes;
  }

  static final _bars = documentSizes.length * Strategy.values.length;

  List<SceneTag> tags() => [
    for (final strategy in Strategy.values)
      if (_value(size, strategy) case final value?)
        SceneTag(
          x: _xOf(size),
          y: 0.5 + _scale.of(value),
          z: _zOf(strategy),
          text: measurement.write(value),
          look: SceneTagLook.chip,
        ),
    for (final (index, option) in documentSizes.indexed)
      SceneTag(
        x: _xOf(index),
        y: 0,
        z: 2.75,
        text: index == size ? option.label : option.short,
        look: index == size ? SceneTagLook.large : SceneTagLook.plain,
      ),
  ];
}
