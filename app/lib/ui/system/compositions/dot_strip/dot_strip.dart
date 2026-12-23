import 'dart:math';

import 'package:flutter/widgets.dart';

import '../../foundations/tokens/tokens.dart';
import '../../primitives/role_text/role_text.dart';
import '../series.dart';

/// Every reading of one series. The band from [low] to [high] shows where the
/// middle value most likely lies.
typedef DotRow = ({
  Series series,
  List<double> values,
  double median,
  double low,
  double high,
});

/// Shows every single reading, so that spread and outliers stay visible.
class DotStrip extends StatelessWidget {
  const DotStrip({super.key, required this.rows, required this.write});

  final List<DotRow> rows;

  /// Writes a value with its unit.
  final String Function(double value) write;

  @override
  Widget build(BuildContext context) {
    final all = [for (final row in rows) ...row.values];
    final least = all.reduce(min), most = all.reduce(max);
    return Column(
      children: [
        for (final row in rows)
          Semantics(
            label: '${row.series.name}, middle ${write(row.median)}',
            child: SeriesLine(
              series: row.series,
              child: CustomPaint(
                size: Size.fromHeight(Extent.rowTight.pixels),
                painter: _Dots(row, least, most),
              ),
            ),
          ),
        Padding(
          padding: EdgeInsets.only(
            left: Extent.badge.pixels + Space.near.pixels,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final value in [least, most])
                RoleText(write(value), role: TextRole.mark, tone: Tone.inkSoft),
            ],
          ),
        ),
      ],
    );
  }
}

class _Dots extends CustomPainter {
  const _Dots(this.row, this.least, this.most);

  final DotRow row;
  final double least;
  final double most;

  static const _dot = 2.5;

  @override
  void paint(Canvas canvas, Size size) {
    final span = most - least;
    final middle = size.height / 2;
    double x(double value) =>
        _dot +
        (span == 0 ? 0.5 : (value - least) / span) * (size.width - 2 * _dot);
    final color = row.series.tone.color;
    final pale = Paint()..color = color.withValues(alpha: 0.45);
    for (final (index, value) in row.values.indexed) {
      // Spreads equal values a little, always in the same way.
      final offset = (index * 7 % 5 - 2) * 1.9;
      canvas.drawCircle(Offset(x(value), middle + offset), _dot, pale);
    }
    canvas
      ..drawRRect(
        RRect.fromLTRBR(
          x(row.low),
          middle - 8,
          max(x(row.high), x(row.low) + 2),
          middle + 8,
          const Radius.circular(2),
        ),
        Paint()..color = color.withValues(alpha: 0.3),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(x(row.median), middle),
            width: 2.4,
            height: 18,
          ),
          const Radius.circular(1.2),
        ),
        Paint()..color = color,
      );
  }

  @override
  bool shouldRepaint(_Dots old) =>
      old.row != row || old.least != least || old.most != most;
}
