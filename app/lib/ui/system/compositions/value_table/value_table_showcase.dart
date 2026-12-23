import '../../showcase/sample_series.dart';
import '../../showcase/showcase.dart';
import 'value_table.dart';

final valueTableShowcase = Showcase(
  name: 'ValueTable',
  purpose: 'Many measurements of a few series, as plain numbers.',
  tokens: const ['size.row', 'color.well', 'text.label'],
  examples: {
    'Regular': Playable(
      0,
      (value, onChanged) => ValueTable(
        corner: 'Corner',
        columns: sampleSeries,
        rows: const [
          (name: 'Leads', values: ['1', '2', '3'], best: 0),
          (name: 'No leader', values: ['2', '2', '2'], best: null),
        ],
        selected: value,
        onSelected: onChanged,
      ),
    ),
  },
);
