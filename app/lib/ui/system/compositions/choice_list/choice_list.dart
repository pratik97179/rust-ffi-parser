import 'package:flutter/widgets.dart';

import '../../foundations/behaviours/pressable.dart';
import '../../foundations/layout/responsive.dart';
import '../../foundations/tokens/tokens.dart';
import '../../primitives/role_text/role_text.dart';
import '../row_highlight.dart';

typedef ListChoice = ({String lead, String text, String aside});

/// A list to pick one line from.
class ChoiceList extends StatelessWidget {
  const ChoiceList({
    super.key,
    required this.choices,
    required this.selected,
    required this.onSelected,
  });

  final List<ListChoice> choices;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final (index, choice) in choices.indexed)
        Pressable(
          onPressed: () => onSelected(index),
          selected: index == selected,
          depth: 1,
          child: Container(
            constraints: BoxConstraints(minHeight: Extent.target.pixels),
            decoration: rowDecoration(
              isSelected: index == selected,
              isFirst: index == 0,
            ),
            child: Row(
              spacing: Space.near.pixels,
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: Extent.keyColumn.scaled(context),
                  ),
                  child: RoleText(
                    choice.lead,
                    role: TextRole.label,
                    emphasis: TextEmphasis.strong,
                  ),
                ),
                Expanded(child: RoleText(choice.text, role: TextRole.label)),
                RoleText(choice.aside, role: TextRole.note, tone: Tone.inkSoft),
              ],
            ),
          ),
        ),
    ],
  );
}
