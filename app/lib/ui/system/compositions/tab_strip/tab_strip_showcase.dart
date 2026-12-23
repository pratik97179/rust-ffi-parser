import '../../showcase/showcase.dart';
import 'tab_strip.dart';

final tabStripShowcase = Showcase(
  name: 'TabStrip',
  purpose: 'Switches between the main screens.',
  tokens: const ['size.target', 'color.accent'],
  examples: {
    'Regular': Playable(
      0,
      (value, onChanged) => TabStrip(
        labels: const ['One', 'Two', 'Three'],
        selected: value,
        onSelected: onChanged,
      ),
    ),
  },
);
