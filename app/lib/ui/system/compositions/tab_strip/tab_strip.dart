import 'package:flutter/widgets.dart';

import '../../foundations/behaviours/pressable.dart';
import '../../foundations/layout/responsive.dart';
import '../../foundations/tokens/tokens.dart';
import '../../primitives/role_text/role_text.dart';

/// Switches between the main screens. Sits at the bottom of the app.
class TabStrip extends StatelessWidget {
  const TabStrip({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelected,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  static const _markHeight = 3.0;

  /// The space that the strip takes, with the system's own bar below it.
  static double heightOf(BuildContext context) =>
      Extent.target.pixels +
      _markHeight +
      MediaQuery.viewPaddingOf(context).bottom.clamp(Space.near.pixels, 100);

  @override
  Widget build(BuildContext context) => Container(
    height: heightOf(context),
    alignment: Alignment.topCenter,
    decoration: BoxDecoration(
      color: Tone.sheet.color,
      border: Border(top: BorderSide(color: Tone.line.color)),
    ),
    child: MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: drawingScaler(context)),
      child: Row(
        children: [
          for (final (index, label) in labels.indexed)
            Expanded(
              child: Pressable(
                onPressed: () => onSelected(index),
                selected: index == selected,
                child: SizedBox(
                  height: Extent.target.pixels + _markHeight - 1,
                  child: Column(
                    children: [
                      FractionallySizedBox(
                        widthFactor: 0.5,
                        child: ColoredBox(
                          color: index == selected
                              ? Tone.accent.color
                              : Tone.sheet.color,
                          child: const SizedBox(
                            height: _markHeight,
                            width: double.infinity,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Center(
                          child: RoleText(
                            label,
                            tone: index == selected ? Tone.ink : Tone.inkSoft,
                            emphasis: index == selected
                                ? TextEmphasis.strong
                                : TextEmphasis.regular,
                            lines: 1,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
