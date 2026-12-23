import 'package:flutter/widgets.dart';

import '../../foundations/tokens/tokens.dart';
import '../role_text/role_text.dart';

/// A letter on a colored square. The letter keeps the meaning clear without
/// the color.
class KeyBadge extends StatelessWidget {
  const KeyBadge(this.letter, {super.key, required this.tone});

  final String letter;
  final Tone tone;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: Extent.badge.pixels,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: tone.color,
        borderRadius: BorderRadius.circular(Round.mark.pixels),
      ),
      child: Center(
        child: MediaQuery.withNoTextScaling(
          child: RoleText(letter, role: TextRole.badge, tone: Tone.inkInverse),
        ),
      ),
    ),
  );
}
