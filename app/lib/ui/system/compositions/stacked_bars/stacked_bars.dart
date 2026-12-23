import 'package:flutter/widgets.dart';

import '../../foundations/behaviours/pressable.dart';
import '../../foundations/tokens/tokens.dart';
import '../series.dart';

/// One part of a bar. [share] is its part of the longest bar.
typedef BarPart = ({String name, double share, bool isQuiet});
typedef StackedBar = ({Series series, List<BarPart> parts});

/// Shows what each series is made of, on one common scale. Tap a part to pick
/// it.
class StackedBars extends StatelessWidget {
  const StackedBars({
    super.key,
    required this.bars,
    required this.selected,
    required this.onSelected,
  });

  final List<StackedBar> bars;
  final ({int bar, int part}) selected;
  final void Function(int bar, int part) onSelected;

  static const _gap = 1.5;
  static const _busyOpacity = 0.62;
  static const _quietOpacity = 0.24;

  @override
  Widget build(BuildContext context) => Column(
    spacing: Space.hug.pixels,
    children: [
      for (final (index, bar) in bars.indexed)
        SeriesLine(
          series: bar.series,
          child: LayoutBuilder(
            builder: (context, constraints) => Row(
              children: [
                for (final (part, piece) in bar.parts.indexed)
                  SizedBox(
                    width: constraints.maxWidth * piece.share,
                    child: Pressable(
                      onPressed: () => onSelected(index, part),
                      label: '${bar.series.name}, ${piece.name}',
                      selected: selected == (bar: index, part: part),
                      depth: 1,
                      child: _part(
                        bar.series.tone,
                        piece,
                        isSelected: selected == (bar: index, part: part),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
    ],
  );

  Widget _part(Tone tone, BarPart part, {required bool isSelected}) {
    final opacity = switch ((isSelected, part.isQuiet)) {
      (true, _) => 1.0,
      (_, true) => _quietOpacity,
      _ => _busyOpacity,
    };
    return Container(
      height: Extent.bar.pixels,
      margin: EdgeInsets.only(right: part.share > 0.01 ? _gap : 0),
      decoration: BoxDecoration(
        color: tone.color.withValues(alpha: opacity),
        borderRadius: part.share > 0.02 ? BorderRadius.circular(3) : null,
        border: isSelected ? Border.all(color: Tone.ink.color, width: 2) : null,
      ),
    );
  }
}
