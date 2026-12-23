import '../../showcase/sample_series.dart';
import '../../showcase/showcase.dart';
import 'unit_grid.dart';

final unitGridShowcase = Showcase(
  name: 'UnitGrid',
  purpose:
      'Shows a count as boxes, where empty boxes are the ones '
      'that were lost.',
  tokens: const ['size.row-tight', 'size.key-column'],
  examples: {
    'Regular': UnitGrid(
      boxes: 20,
      rows: [
        for (final (index, series) in sampleSeries.indexed)
          (series: series, missing: index * 4, value: '${index * 4}'),
      ],
    ),
  },
);
