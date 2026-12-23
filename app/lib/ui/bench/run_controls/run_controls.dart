import 'package:flutter/widgets.dart';

import '../../../runs/document.dart';
import '../../system/compositions/step_control/step_control.dart';
import '../../system/foundations/tokens/tokens.dart';
import '../../system/primitives/role_text/role_text.dart';

/// Chooses the document size. Shows a fact or a button on the right.
class RunControls extends StatelessWidget {
  const RunControls({
    super.key,
    required this.size,
    required this.onSizeChanged,
    this.fact,
    this.action,
  });

  final int size;

  /// Null while the size cannot change.
  final ValueChanged<int>? onSizeChanged;

  final String? fact;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Row(
    spacing: Space.near.pixels,
    children: [
      StepControl(
        stops: [for (final size in documentSizes) size.label],
        selected: size,
        onSelected: onSizeChanged,
        lessLabel: 'Smaller file',
        moreLabel: 'Larger file',
      ),
      Expanded(
        child: RoleText(
          fact ?? '',
          role: TextRole.note,
          tone: Tone.inkSoft,
          align: action == null ? TextAlign.end : TextAlign.start,
          lines: 2,
        ),
      ),
      ?action,
    ],
  );
}
