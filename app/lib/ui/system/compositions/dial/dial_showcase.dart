import '../../showcase/showcase.dart';
import 'dial.dart';

final dialShowcase = Showcase(
  name: 'Dial',
  purpose:
      'A ruler that slides under a fixed mark to choose one of a '
      'few stops.',
  tokens: const ['size.dial', 'color.accent', 'spring.gentle'],
  examples: {
    'Regular': Playable(
      1,
      (value, onChanged) => Dial(
        label: 'Example',
        stops: const ['One', 'Two', 'Three', 'Four'],
        selected: value,
        onChanged: (place) => onChanged(place.round()),
      ),
    ),
  },
);
