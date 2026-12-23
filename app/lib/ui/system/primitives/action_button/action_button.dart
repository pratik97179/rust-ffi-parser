import 'package:flutter/widgets.dart';

import '../../foundations/behaviours/pressable.dart';
import '../../foundations/tokens/tokens.dart';
import '../role_text/role_text.dart';
import '../surface/surface.dart';

enum ActionEmphasis { primary, secondary }

/// A button with a word on it. The area to tap is taller than it looks.
class ActionButton extends StatelessWidget {
  const ActionButton(
    this.text, {
    super.key,
    required this.onPressed,
    this.emphasis = ActionEmphasis.primary,
  });

  final String text;

  /// Null disables it.
  final VoidCallback? onPressed;

  final ActionEmphasis emphasis;

  static const _disabledOpacity = 0.4;

  @override
  Widget build(BuildContext context) => Pressable(
    onPressed: onPressed,
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: Extent.target.pixels),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Opacity(
          opacity: onPressed == null ? _disabledOpacity : 1,
          child: Surface(
            tone: switch (emphasis) {
              ActionEmphasis.primary => Tone.accent,
              ActionEmphasis.secondary => Tone.well,
            },
            round: Round.pill,
            minHeight: Extent.control.pixels,
            padding: EdgeInsets.symmetric(horizontal: Space.edge.pixels),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: RoleText(text, emphasis: TextEmphasis.strong, lines: 1),
            ),
          ),
        ),
      ),
    ),
  );
}
