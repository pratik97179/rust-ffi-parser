import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../motion/motion.dart';
import '../tokens/tokens.dart';

/// The one way to make something respond to a tap. It gives way a little under
/// the finger and is announced as a button.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.onPressed,
    required this.child,
    this.label,
    this.selected,
    this.depth = 0.96,
  });

  /// Null disables it.
  final VoidCallback? onPressed;

  /// Read aloud instead of the text inside.
  final String? label;

  /// Set for one of several choices.
  final bool? selected;

  /// The size under the finger. Wide rows use 1, so their text stays still.
  final double depth;

  final Widget child;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _setDown(bool value) => setState(() => _down = value);

  @override
  Widget build(BuildContext context) {
    final onPressed = widget.onPressed;
    final isShrunk = _down && onPressed != null && !isCalm(context);
    return Semantics(
      button: true,
      enabled: onPressed != null,
      selected: widget.selected,
      label: widget.label,
      excludeSemantics: widget.label != null,
      onTap: onPressed,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapDown: (_) => _setDown(true),
        onTapCancel: () => _setDown(false),
        onTapUp: (_) => _setDown(false),
        onTap: onPressed == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onPressed();
              },
        child: AnimatedScale(
          scale: isShrunk ? widget.depth : 1,
          duration: Duration(milliseconds: Spring.snappy.milliseconds ~/ 2),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      ),
    );
  }
}
