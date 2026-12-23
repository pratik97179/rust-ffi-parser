import '../../showcase/sample_series.dart';
import '../../showcase/showcase.dart';
import 'stacked_bars.dart';

final stackedBarsShowcase = Showcase(
  name: 'StackedBars',
  purpose: 'Shows what each series is made of, on one common scale.',
  tokens: const ['size.bar', 'color.ink'],
  examples: {
    'Regular': Playable(
      (bar: 0, part: 0),
      (value, onChanged) => StackedBars(
        selected: value,
        onSelected: (bar, part) => onChanged((bar: bar, part: part)),
        bars: [
          for (final series in sampleSeries)
            (
              series: series,
              parts: const [
                (name: 'Busy', share: 0.5, isQuiet: false),
                (name: 'Quiet', share: 0.3, isQuiet: true),
              ],
            ),
        ],
      ),
    ),
  },
);
