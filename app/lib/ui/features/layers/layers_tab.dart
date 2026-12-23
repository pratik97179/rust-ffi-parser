import 'package:flutter/widgets.dart';

import '../../../runs/strategy.dart';
import '../../bench/frame_section/frame_section.dart';
import '../../bench/gap_verdict/gap_verdict.dart';
import '../../bench/heat_section/heat_section.dart';
import '../../bench/measurement.dart';
import '../../bench/run_controls/run_controls.dart';
import '../../bench/scenes/layer_scene.dart';
import '../../bench/size_curve/size_curve.dart';
import '../../bench/stage_section/stage_section.dart';
import '../../bench/strategy_series.dart';
import '../../bench/strategy_times/strategy_times.dart';
import '../../bench/wording.dart';
import '../../system/compositions/dial/dial.dart';
import '../../system/compositions/meter_rows/meter_rows.dart';
import '../../system/compositions/section/section.dart';
import '../shell/bench_model.dart';

/// Lifts one run apart. Each layer has its own chart.
class LayersTab extends StatelessWidget {
  const LayersTab({super.key, required this.model, required this.frame});

  final BenchModel model;
  final double frame;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Dial(
        label: 'Layer',
        stops: ['Whole run', for (final layer in RunLayer.values) layer.label],
        selected: model.layer.round(),
        onChanged: model.turnLayers,
        stopsInView: 4.6,
      ),
      _content(),
    ],
  );

  RunControls _controls() => RunControls(
    size: model.size,
    onSizeChanged: model.sizeChanged,
    fact: model.run == null ? 'Not measured' : 'Quick run',
  );

  Widget _content() {
    final place = model.layer.round();
    final layer = place == 0 ? null : RunLayer.values[place - 1];
    final run = model.run;
    if (layer == null) {
      return Column(
        children: [
          _controls(),
          StrategyTimes(
            times: model.times,
            longest: model.longestTime,
            selected: model.strategy,
            onSelected: model.selectStrategy,
          ),
        ],
      );
    }
    if (layer == RunLayer.file) return _file();
    if (layer == RunLayer.time) {
      return SizeCurve(
        runs: model.runs,
        measurement: Measurement.total,
        frame: frame,
        selected: model.size,
        onSelected: model.sizeChanged,
      );
    }
    if (layer == RunLayer.memory) {
      return const Section(
        title: 'Memory',
        note:
            'Quick runs cannot measure memory. It needs a fresh app for each '
            'reading.',
      );
    }
    if (run == null) {
      return Section(
        title: layer.label,
        note: 'Start a run of this size to fill this layer.',
      );
    }
    return switch (layer) {
      RunLayer.stages => StageSection(
        run: run,
        selected: model.stage,
        onSelected: model.selectStage,
      ),
      RunLayer.freezes => FrameSection(run: run, frame: frame),
      _ => SectionPair(
        first: HeatSection(run: run),
        second: GapVerdict(run: run),
      ),
    };
  }

  Widget _file() {
    final document = model.document;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _controls(),
        Section(
          title: 'Values in the file',
          note:
              'Every strategy builds all of them. Lighter blocks are numbers.',
          child: MeterRows(
            selected: model.strategy.index,
            onSelected: (index) => model.selectStrategy(Strategy.values[index]),
            rows: [
              for (final strategy in Strategy.values)
                (
                  series: strategy.series,
                  share: document == null ? 0 : 1,
                  value: document == null
                      ? noValue
                      : writeCount(document.length),
                  caption: null,
                ),
            ],
          ),
        ),
      ],
    );
  }
}
