import '../../primitives/meter/meter.dart';
import '../../showcase/sample_series.dart';
import '../../showcase/showcase.dart';
import 'meter_rows.dart';

final meterRowsShowcase = Showcase(
  name: 'MeterRows',
  purpose: 'Compares one number between series with a bar for each.',
  tokens: const ['size.row-tight', 'size.value-column', 'text.figure'],
  examples: {
    for (final size in MeterSize.values)
      size.name: Playable(
        0,
        (value, onChanged) => MeterRows(
          size: size,
          selected: value,
          onSelected: onChanged,
          rows: [
            for (final (index, series) in sampleSeries.indexed)
              (
                series: series,
                share: (index + 1) / 3,
                value: '${index + 1}',
                caption: 'Ready',
              ),
          ],
        ),
      ),
  },
);
