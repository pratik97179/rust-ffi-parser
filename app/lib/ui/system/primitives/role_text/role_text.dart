import 'package:flutter/widgets.dart';

import '../../foundations/tokens/tokens.dart';

enum TextEmphasis { regular, strong }

/// The style of a [TextRole], for the few places that paint text themselves.
TextStyle styleOf(
  TextRole role, {
  Tone tone = Tone.ink,
  TextEmphasis emphasis = TextEmphasis.regular,
}) {
  final weight = emphasis == TextEmphasis.strong ? 800 : role.weight;
  return TextStyle(
    fontFamily: 'Schibsted Grotesk',
    fontSize: role.size,
    height: role.line,
    letterSpacing: role.size * role.tracking,
    fontVariations: [FontVariation.weight(weight.toDouble())],
    color: tone.color,
    decoration: TextDecoration.none,
  );
}

/// The one way to show text. Its look comes from what the text is for.
class RoleText extends StatelessWidget {
  const RoleText(
    this.text, {
    super.key,
    this.role = TextRole.body,
    this.tone = Tone.ink,
    this.emphasis = TextEmphasis.regular,
    this.align = TextAlign.start,
    this.lines,
  });

  final String text;
  final TextRole role;
  final Tone tone;
  final TextEmphasis emphasis;
  final TextAlign align;

  /// The most lines to show. Longer text ends with dots.
  final int? lines;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: styleOf(role, tone: tone, emphasis: emphasis),
    textAlign: align,
    maxLines: lines,
    overflow: lines == null ? null : TextOverflow.ellipsis,
  );
}
