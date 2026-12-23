import 'package:flutter/widgets.dart';

import '../../foundations/behaviours/pressable.dart';
import '../../foundations/tokens/tokens.dart';
import '../surface/surface.dart';

/// A round button with a picture on it. The area to tap is larger than it
/// looks.
class IconActionButton extends StatelessWidget {
  const IconActionButton(
    this.icon, {
    super.key,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;

  /// Says what it does, because it has no text.
  final String label;

  /// Null disables it.
  final VoidCallback? onPressed;

  static const _iconSize = 18.0;
  static const _disabledOpacity = 0.35;

  @override
  Widget build(BuildContext context) => Pressable(
    onPressed: onPressed,
    label: label,
    depth: 0.92,
    child: SizedBox(
      width: Extent.target.pixels,
      height: Extent.target.pixels,
      child: Center(
        child: Opacity(
          opacity: onPressed == null ? _disabledOpacity : 1,
          child: Surface(
            tone: Tone.well,
            round: Round.pill,
            minWidth: Extent.controlCompact.pixels,
            minHeight: Extent.controlCompact.pixels,
            child: Icon(icon, size: _iconSize, color: Tone.ink.color),
          ),
        ),
      ),
    ),
  );
}
