import 'package:flutter/widgets.dart';

import '../../foundations/behaviours/pressable.dart';
import '../../foundations/layout/responsive.dart';
import '../../foundations/tokens/tokens.dart';
import '../../primitives/meter/meter.dart';
import '../../primitives/role_text/role_text.dart';
import '../series.dart';

typedef MeterRow = ({
  Series series,
  double share,
  String value,
  String? caption,
});

/// Compares one number between series with a bar for each.
class MeterRows extends StatelessWidget {
  const MeterRows({
    super.key,
    required this.rows,
    this.size = MeterSize.thin,
    this.selected,
    this.onSelected,
  });

  final List<MeterRow> rows;
  final MeterSize size;
  final int? selected;
  final ValueChanged<int>? onSelected;

  @override
  Widget build(BuildContext context) => Column(
    spacing: Space.hug.pixels,
    children: [
      for (final (index, row) in rows.indexed)
        _pressable(
          index,
          Semantics(
            label: [row.series.name, ?row.caption, row.value].join(', '),
            excludeSemantics: true,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: Extent.rowTight.pixels),
              child: SeriesLine(
                series: row.series,
                trailing: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: Extent.valueColumn.scaled(context),
                  ),
                  child: RoleText(
                    row.value,
                    role: TextRole.figure,
                    align: TextAlign.end,
                  ),
                ),
                child: Meter(
                  share: row.share,
                  tone: row.series.tone,
                  size: size,
                  caption: row.caption,
                ),
              ),
            ),
          ),
        ),
    ],
  );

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
