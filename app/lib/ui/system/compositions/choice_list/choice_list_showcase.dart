import '../../showcase/showcase.dart';
import 'choice_list.dart';

final choiceListShowcase = Showcase(
  name: 'ChoiceList',
  purpose: 'A list to pick one line from.',
  tokens: const ['size.target', 'color.well', 'color.line'],
  examples: {
    'Regular': Playable(
      0,
      (value, onChanged) => ChoiceList(
        choices: const [
          (lead: 'A', text: 'First line', aside: 'New'),
          (lead: 'B', text: 'Second line', aside: 'Old'),
        ],
        selected: value,
        onSelected: onChanged,
      ),
    ),
  },
);
