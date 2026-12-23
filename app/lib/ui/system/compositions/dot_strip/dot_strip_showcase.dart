import '../../showcase/sample_series.dart';
import '../../showcase/showcase.dart';
import 'dot_strip.dart';

final dotStripShowcase = Showcase(
  name: 'DotStrip',
  purpose:
      'Shows every single reading, so that spread and outliers '
      'stay visible.',
  tokens: const ['size.row-tight', 'text.mark'],
  examples: {
    'Regular': DotStrip(
      write: (value) => value.toStringAsFixed(1),
      rows: [
        for (final series in sampleSeries)
          (
            series: series,
            values: const [1, 2, 2.2, 2.4, 3, 6],
            median: 2.3,
            low: 2,
            high: 3,
          ),
      ],
    ),
  },
);
