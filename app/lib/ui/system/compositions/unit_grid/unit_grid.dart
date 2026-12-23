import 'package:flutter/widgets.dart';

import '../../foundations/layout/responsive.dart';
import '../../foundations/tokens/tokens.dart';
import '../../primitives/role_text/role_text.dart';
import '../series.dart';

/// [missing] of the boxes are empty. [value] is the exact number.
typedef UnitRow = ({Series series, int missing, String value});

/// Shows a count as boxes, where empty boxes are the ones that were lost.
class UnitGrid extends StatelessWidget {
  const UnitGrid({super.key, required this.rows, required this.boxes});

  final List<UnitRow> rows;

  /// How many boxes each line has.
  final int boxes;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final row in rows)
        Semantics(
          label: '${row.series.name}, ${row.value}',
          excludeSemantics: true,
          child: SeriesLine(
            series: row.series,
            trailing: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: Extent.keyColumn.scaled(context),
              ),
              child: RoleText(
                row.value,
                role: TextRole.figure,
                align: TextAlign.end,
              ),
            ),
            child: CustomPaint(
              size: Size.fromHeight(Extent.rowTight.pixels),
              painter: _Boxes(row, boxes),
            ),
          ),
        ),
    ],
  );
}

class _Boxes extends CustomPainter {
  const _Boxes(this.row, this.boxes);

  final UnitRow row;
  final int boxes;

  @override
  void paint(Canvas canvas, Size size) {
    final pitch = size.width / boxes;
    final color = row.series.tone.color;
    final full = Paint()..color = color.withValues(alpha: 0.8);
    final empty = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (var i = 0; i < boxes; i++) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(i * pitch + 1, 3, pitch - 3, size.height - 6),
          const Radius.circular(3),
        ),
        i < row.missing ? empty : full,
      );
    }
  }

  @override
  bool shouldRepaint(_Boxes old) => old.row != row || old.boxes != boxes;
}
