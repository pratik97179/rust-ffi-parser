import '../../showcase/sample_series.dart';
import '../../showcase/showcase.dart';
import 'line_chart.dart';

final lineChartShowcase = Showcase(
  name: 'LineChart',
  purpose: 'Shows how values change along an ordered axis.',
  tokens: const ['text.mark', 'color.well', 'color.accent'],
  examples: {
    'With a limit': Playable(
      2,
      (value, onChanged) => LineChart(
        description: 'Example',
        lines: [
          for (final (index, series) in sampleSeries.indexed)
            (series: series, values: [1, 2.0 + index, 4, 8.0 - index, 16]),
        ],
        labels: const ['1', '2', '3', '4', '5'],
        scale: ChartScale.logarithmic,
        limit: (value: 6, label: 'Limit'),
        selected: value,
        onSelected: onChanged,
      ),
    ),
    'Missing values': LineChart(
      description: 'Example',
      shape: ChartShape.compact,
      lines: [
        (series: sampleSeries.first, values: const [1, null, 3]),
      ],
      labels: const ['1', '2', '3'],
    ),
  },
);
