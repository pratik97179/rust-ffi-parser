import 'package:flutter/widgets.dart';

import '../foundations/tokens/tokens.dart';
import '../primitives/key_badge/key_badge.dart';

/// Something that is compared with others in charts and tables. It keeps its
/// letter and color everywhere.
class Series {
  const Series({required this.letter, required this.name, required this.tone});

  final String letter;
  final String name;
  final Tone tone;
}

/// One line of a chart: whose it is, the drawing, and an optional value.
class SeriesLine extends StatelessWidget {
  const SeriesLine({
    super.key,
    required this.series,
    required this.child,
    this.trailing,
  });

  final Series series;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
    spacing: Space.near.pixels,
    children: [
      KeyBadge(series.letter, tone: series.tone),
      Expanded(child: child),
      ?trailing,
    ],
  );
}
