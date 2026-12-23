import 'package:flutter/widgets.dart';

import '../../foundations/tokens/tokens.dart';

/// A filled region.
class Surface extends StatelessWidget {
  const Surface({
    super.key,
    this.tone = Tone.sheet,
    this.round,
    this.minHeight = 0,
    this.minWidth = 0,
    this.padding = EdgeInsets.zero,
    this.child,
  });

  final Tone tone;
  final Round? round;
  final double minHeight;
  final double minWidth;
  final EdgeInsets padding;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Container(
    constraints: BoxConstraints(minHeight: minHeight, minWidth: minWidth),
    padding: padding,
    decoration: BoxDecoration(
      color: tone.color,
      borderRadius: round == null ? null : BorderRadius.circular(round!.pixels),
    ),
    child: child,
  );
}
