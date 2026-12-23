import '../../foundations/tokens/tokens.dart';
import '../../showcase/showcase.dart';
import 'surface.dart';

final surfaceShowcase = Showcase(
  name: 'Surface',
  purpose: 'A filled region.',
  tokens: const ['color.sheet', 'round.*'],
  examples: {
    for (final tone in [Tone.sheet, Tone.well, Tone.room])
      tone.name: Surface(
        tone: tone,
        round: Round.tag,
        minWidth: 120,
        minHeight: 32,
      ),
  },
);
