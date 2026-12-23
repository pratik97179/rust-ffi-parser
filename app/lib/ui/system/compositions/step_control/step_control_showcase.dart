import '../../showcase/showcase.dart';
import 'step_control.dart';

final stepControlShowcase = Showcase(
  name: 'StepControl',
  purpose: 'Moves through an ordered list, one step at a time.',
  tokens: const ['text.measure', 'size.size-column'],
  examples: {
    'Regular': Playable(
      1,
      (value, onChanged) => StepControl(
        stops: const ['1', '2', '3'],
        selected: value,
        onSelected: onChanged,
        lessLabel: 'Less',
        moreLabel: 'More',
      ),
    ),
    'Disabled': const StepControl(
      stops: ['1', '2', '3'],
      selected: 1,
      onSelected: null,
      lessLabel: 'Less',
      moreLabel: 'More',
    ),
  },
);
