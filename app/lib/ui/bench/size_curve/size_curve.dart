import 'package:flutter/widgets.dart';

import '../../../runs/document.dart';
import '../../../runs/quick_run.dart';
import '../../../runs/strategy.dart';
import '../../system/compositions/line_chart/line_chart.dart';
import '../../system/compositions/section/section.dart';
import '../measurement.dart';
import '../strategy_series.dart';
import '../wording.dart';

/// The chosen measurement for every size that was measured.
class SizeCurve extends StatelessWidget {
  const SizeCurve({
    super.key,
    required this.runs,
    required this.measurement,
    required this.frame,
    required this.selected,
    required this.onSelected,
  });

  /// By place in the list of document sizes.
  final Map<int, QuickRun> runs;

  final Measurement measurement;
  final double frame;
  final int selected;

  /// Null while the size cannot change.
  final ValueChanged<int>? onSelected;

  @override
  Widget build(BuildContext context) {
    double? valueAt(int size, Strategy strategy) => switch (runs[size]) {
      null => null,
      final run => measurement.of(run, strategy, frame: frame),
    };
    return Section(
      title: '${measurement.label} by size',
      aside: 'Drag to choose a size',
      note: switch (measurement) {
        Measurement.memory ||
        Measurement.rustMemory => 'Quick runs cannot measure memory.',
        _ when runs.length < 2 => 'Run more sizes to see how the lines cross.',
        _ => null,
      },
      child: LineChart(
        description: '${measurement.label} for each document size',
        scale: measurement == Measurement.missed
            ? ChartScale.linear
            : ChartScale.logarithmic,
        lines: [
          for (final strategy in Strategy.values)
            (
              series: strategy.series,
              values: [
                for (var size = 0; size < documentSizes.length; size++)
                  valueAt(size, strategy),
              ],
            ),
        ],
        labels: [for (final size in documentSizes) size.short],
        limit: measurement.isTime
            ? (value: frame, label: 'One frame, ${writeMilliseconds(frame)}')
            : null,
        selected: selected,
        onSelected: onSelected,
      ),
    );
  }
}
