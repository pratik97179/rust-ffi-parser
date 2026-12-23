import 'package:flutter/widgets.dart';

import '../../../runs/strategy.dart';
import '../../system/compositions/section/section.dart';
import '../../system/compositions/series.dart';
import '../../system/foundations/layout/responsive.dart';
import '../../system/foundations/tokens/tokens.dart';
import '../../system/primitives/role_text/role_text.dart';
import '../strategy_series.dart';

typedef LogLine = ({int number, Strategy strategy, String text, String value});

/// The newest lines of a run. Its height stays the same while lines arrive.
class RunLog extends StatelessWidget {
  const RunLog({
    super.key,
    required this.title,
    required this.aside,
    required this.lines,
  });

  static const length = 5;

  final String title;
  final String aside;

  /// At most [length] lines, oldest first.
  final List<LogLine> lines;

  @override
  Widget build(BuildContext context) => Section(
    title: title,
    aside: aside,
    child: Column(
      children: [
        for (var i = lines.length; i < length; i++) const RoleText(' '),
        for (final (index, line) in lines.indexed)
          Opacity(
            // Older lines fade.
            opacity: 1 - (lines.length - 1 - index) * 0.15,
            child: Row(
              spacing: Space.near.pixels,
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: Extent.numberColumn.scaled(context),
                  ),
                  child: RoleText(
                    '${line.number}',
                    role: TextRole.note,
                    tone: Tone.inkSoft,
                  ),
                ),
                Expanded(
                  child: SeriesLine(
                    series: line.strategy.series,
                    trailing: RoleText(line.value, role: TextRole.figure),
                    child: RoleText(
                      line.text,
                      role: TextRole.note,
                      tone: Tone.inkSoft,
                      lines: 1,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
