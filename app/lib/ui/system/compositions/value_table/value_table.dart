import 'package:flutter/widgets.dart';

import '../../foundations/behaviours/pressable.dart';
import '../../foundations/layout/responsive.dart';
import '../../foundations/tokens/tokens.dart';
import '../../primitives/key_badge/key_badge.dart';
import '../../primitives/role_text/role_text.dart';
import '../row_highlight.dart';
import '../series.dart';

/// One line of a table. [best] marks the column that stands out.
typedef ValueRow = ({String name, List<String> values, int? best});

/// Many measurements of a few series, as plain numbers.
///
/// Its rows are lower than the usual size for a finger, so that seven fit above
/// the fold. This was accepted with the design.
class ValueTable extends StatelessWidget {
  const ValueTable({
    super.key,
    required this.corner,
    required this.columns,
    required this.rows,
    this.selected,
    this.onSelected,
  });

  /// What all values have in common.
  final String corner;

  final List<Series> columns;
  final List<ValueRow> rows;
  final int? selected;
  final ValueChanged<int>? onSelected;

  static const _nameShare = 5;
  static const _valueShare = 3;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      _line(
        context,
        RoleText(corner, role: TextRole.note, tone: Tone.inkSoft, lines: 1),
        [
          for (final series in columns)
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              spacing: Space.hug.pixels,
              children: [
                KeyBadge(series.letter, tone: series.tone),
                Flexible(
                  child: RoleText(
                    series.name,
                    role: TextRole.note,
                    tone: Tone.inkSoft,
                    lines: 1,
                  ),
                ),
              ],
            ),
        ],
      ),
      for (final (index, row) in rows.indexed)
        DecoratedBox(
          decoration: rowDecoration(isSelected: index == selected),
          child: _pressable(
            index,
            _row(context, row, isSelected: index == selected),
          ),
        ),
    ],
  );

  Widget _row(BuildContext context, ValueRow row, {required bool isSelected}) =>
      _line(
        context,
        RoleText(
          row.name,
          role: TextRole.label,
          emphasis: isSelected ? TextEmphasis.strong : TextEmphasis.regular,
          lines: 1,
        ),
        [
          for (final (column, value) in row.values.indexed)
            RoleText(
              value,
              role: TextRole.label,
              tone: column == row.best ? Tone.ink : Tone.inkSoft,
              emphasis: column == row.best
                  ? TextEmphasis.strong
                  : TextEmphasis.regular,
              align: TextAlign.end,
              lines: 1,
            ),
        ],
      );

  /// Large text gets a line for the name and one for the values.
  Widget _line(BuildContext context, Widget name, List<Widget> values) {
    final cells = [
      for (final value in values) Expanded(flex: _valueShare, child: value),
    ];
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: Extent.row.pixels),
      child: isLargeText(context)
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                name,
                Row(children: cells),
              ],
            )
          : Row(
              children: [
                Expanded(flex: _nameShare, child: name),
                ...cells,
              ],
            ),
    );
  }

  Widget _pressable(int index, Widget child) {
    final onSelected = this.onSelected;
    if (onSelected == null) return child;
    return Pressable(
      onPressed: () => onSelected(index),
      selected: index == selected,
      depth: 1,
      child: child,
    );
  }
}
