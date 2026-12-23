import '../../showcase/sample_series.dart';
import '../../showcase/showcase.dart';
import 'key_badge.dart';

final keyBadgeShowcase = Showcase(
  name: 'KeyBadge',
  purpose:
      'A letter on a colored square, so that meaning never '
      'depends on color alone.',
  tokens: const ['size.badge', 'round.mark', 'text.badge'],
  examples: {
    for (final series in sampleSeries)
      series.name: KeyBadge(series.letter, tone: series.tone),
  },
);
