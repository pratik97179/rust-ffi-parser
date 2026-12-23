import '../../foundations/tokens/tokens.dart';
import '../../showcase/showcase.dart';
import 'meter.dart';

final meterShowcase = Showcase(
  name: 'Meter',
  purpose: 'A bar that fills by a share between 0 and 1.',
  tokens: const ['size.meter', 'size.meter-thin', 'color.well'],
  examples: {
    'Regular with a caption': const Meter(
      share: 0.6,
      tone: Tone.seriesFirst,
      caption: 'Ready',
    ),
    'Thin': const Meter(
      share: 0.6,
      tone: Tone.seriesFirst,
      size: MeterSize.thin,
    ),
    'Empty': const Meter(share: 0, tone: Tone.seriesFirst),
  },
);
