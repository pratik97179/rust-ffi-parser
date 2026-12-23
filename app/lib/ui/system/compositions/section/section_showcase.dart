import '../../foundations/tokens/tokens.dart';
import '../../primitives/meter/meter.dart';
import '../../showcase/showcase.dart';
import 'section.dart';

final sectionShowcase = Showcase(
  name: 'Section',
  purpose:
      'The frame of every block of content: a title, a short '
      'fact, and one thing below.',
  tokens: const ['text.heading', 'text.note', 'space.near'],
  examples: {
    'List with a pair': const SectionList(
      children: [
        Section(
          title: 'Title',
          aside: 'Fact',
          note: 'A sentence below.',
          child: Meter(share: 0.4, tone: Tone.accent),
        ),
        SectionPair(
          first: Section(title: 'First', aside: 'A'),
          second: Section(title: 'Second', aside: 'B'),
        ),
      ],
    ),
  },
);
