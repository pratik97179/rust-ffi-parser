import '../../showcase/showcase.dart';
import 'action_button.dart';

final actionButtonShowcase = Showcase(
  name: 'ActionButton',
  purpose: 'A button with a word on it.',
  tokens: const ['color.accent', 'color.well', 'size.control', 'size.target'],
  examples: {
    'Primary': ActionButton('Start', onPressed: () {}),
    'Secondary': ActionButton(
      'Skip',
      emphasis: ActionEmphasis.secondary,
      onPressed: () {},
    ),
    'Disabled': const ActionButton('Start', onPressed: null),
  },
);
