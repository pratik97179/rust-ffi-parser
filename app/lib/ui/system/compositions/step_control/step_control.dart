import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

import '../../primitives/icon_action_button/icon_action_button.dart';
import '../../primitives/role_text/role_text.dart';
import '../../foundations/layout/responsive.dart';
import '../../foundations/tokens/tokens.dart';

/// Moves through an ordered list, one step at a time.
class StepControl extends StatelessWidget {
  const StepControl({
    super.key,
    required this.stops,
    required this.selected,
    required this.onSelected,
    required this.lessLabel,
    required this.moreLabel,
  });

  final List<String> stops;
  final int selected;

  /// Null disables both buttons.
  final ValueChanged<int>? onSelected;

  final String lessLabel;
  final String moreLabel;

  VoidCallback? _moveTo(int index) =>
      onSelected == null || index < 0 || index >= stops.length
      ? null
      : () => onSelected!(index);

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconActionButton(
        Icons.remove,
        label: lessLabel,
        onPressed: _moveTo(selected - 1),
      ),
      ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: Extent.sizeColumn.scaled(context),
        ),
        child: RoleText(
          stops[selected],
          role: TextRole.measure,
          align: TextAlign.center,
        ),
      ),
      IconActionButton(
        Icons.add,
        label: moreLabel,
        onPressed: _moveTo(selected + 1),
      ),
    ],
  );
}
