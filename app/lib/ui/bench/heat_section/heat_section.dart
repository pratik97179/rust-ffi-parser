import 'dart:math';

import 'package:flutter/widgets.dart';

import '../../../runs/quick_run.dart';
import '../../system/compositions/line_chart/line_chart.dart';
import '../../system/compositions/section/section.dart';
import '../../system/compositions/series.dart';
import '../../system/foundations/tokens/tokens.dart';

/// The heat level that the phone reported during a run.
class HeatSection extends StatelessWidget {
  const HeatSection({super.key, required this.run});

  final QuickRun run;

  static const _levels = ['Normal', 'Warm', 'Hot', 'Critical'];

  static String _name(int level) =>
      level < 0 ? 'Unknown' : _levels[min(level, _levels.length - 1)];

  @override
  Widget build(BuildContext context) {
    final highest = run.readings.map((reading) => reading.heat).reduce(max);
    return Section(
      title: 'Heat',
      aside: _name(highest),
      child: LineChart(
        shape: ChartShape.compact,
        description: 'Heat level during the run, at most ${_name(highest)}',
        lines: [
          (
            series: const Series(letter: 'H', name: 'Heat', tone: Tone.accent),
            values: [
              for (final reading in run.readings)
                max(0, reading.heat).toDouble(),
            ],
          ),
        ],
        labels: [
          for (var i = 0; i < run.readings.length; i++)
            i == 0 ? 'Start' : '${i + 1}',
        ],
      ),
    );
  }
}
