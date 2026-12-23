import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../foundations/layout/responsive.dart';
import '../../foundations/tokens/tokens.dart';
import '../../primitives/role_text/role_text.dart';
import '../series.dart';

/// One line. Places without a value are left out.
typedef ChartLine = ({Series series, List<double?> values});

enum ChartScale { linear, logarithmic }

/// The height of a chart as a share of its width, within limits.
enum ChartShape {
  full(0.42, least: 130, most: 240),
  compact(0.36, least: 52, most: 90);

  const ChartShape(this._share, {required this.least, required this.most});

  final double _share;
  final double least;
  final double most;

  double heightFor(double width) => (width * _share).clamp(least, most);
}

/// Shows how values change along an ordered axis. Drag across it to pick a
/// place. Each series also has its own point shape.
class LineChart extends StatelessWidget {
  const LineChart({
    super.key,
    required this.description,
    required this.lines,
    required this.labels,
    this.scale = ChartScale.linear,
    this.limit,
    this.selected,
    this.onSelected,
    this.shape = ChartShape.full,
  });

  /// Read aloud in place of the picture.
  final String description;

  final List<ChartLine> lines;
  final List<String> labels;
  final ChartScale scale;

  /// A line across the chart that the values are held against.
  final ({double value, String label})? limit;

  final int? selected;
  final ValueChanged<int>? onSelected;
  final ChartShape shape;

  void _pick(double x, double width) {
    final place = _Plot.placeAt(x, width, labels.length);
    if (place == selected) return;
    HapticFeedback.selectionClick();
    onSelected!(place);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final chart = CustomPaint(
        size: Size(constraints.maxWidth, shape.heightFor(constraints.maxWidth)),
        painter: _Plot(this, drawingScaler(context)),
      );
      return Semantics(
        label: description,
        image: true,
        child: onSelected == null
            ? chart
            : GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTapDown: (details) =>
                    _pick(details.localPosition.dx, constraints.maxWidth),
                onHorizontalDragUpdate: (details) =>
                    _pick(details.localPosition.dx, constraints.maxWidth),
                child: chart,
              ),
      );
    },
  );
}

class _Plot extends CustomPainter {
  _Plot(this.chart, this.scaler);

  final LineChart chart;
  final TextScaler scaler;

  static const _inset = 14.0;
  static const _top = 12.0;
  static const _mostLabels = 10;

  static double _xOf(int place, double width, int count) =>
      _inset + place * (width - 2 * _inset) / max(1, count - 1);

  static int placeAt(double x, double width, int count) =>
      ((x - _inset) / (width - 2 * _inset) * (count - 1)).round().clamp(
        0,
        count - 1,
      );

  double _scaled(double value) => switch (chart.scale) {
    ChartScale.linear => value,
    ChartScale.logarithmic => log(max(value, 1e-9)),
  };

  @override
  void paint(Canvas canvas, Size size) {
    final labelHeight = scaler.scale(TextRole.mark.size * TextRole.mark.line);
    final bottom = size.height - labelHeight - 6;
    final count = chart.labels.length;
    double x(int place) => _xOf(place, size.width, count);

    if (chart.selected case final selected?) {
      final band = (size.width - 2 * _inset) / max(1, count - 1) * 0.88;
      canvas.drawRRect(
        RRect.fromLTRBR(
          x(selected) - band / 2,
          0,
          x(selected) + band / 2,
          bottom + 6,
          Radius.circular(Round.tag.pixels),
        ),
        Paint()..color = Tone.well.color,
      );
    }
    for (var i = 0; i < count; i++) {
      final isEnd = i == 0 || i == count - 1;
      if (count > _mostLabels && !isEnd) continue;
      _write(canvas, size, chart.labels[i], x(i), size.height - labelHeight, i);
    }

    final values = [
      for (final line in chart.lines) ...line.values.nonNulls.map(_scaled),
    ];
    if (values.isEmpty) return;
    var low = values.reduce(min), high = values.reduce(max);
    if (chart.scale == ChartScale.linear) low = min(0, low);
    if (high - low < 1e-9) high = low + 1;
    double y(double value) =>
        bottom - (_scaled(value) - low) / (high - low) * (bottom - _top);

    if (chart.limit case final limit?
        when _scaled(limit.value) > low && _scaled(limit.value) < high) {
      final at = y(limit.value);
      canvas.drawLine(
        Offset(8, at),
        Offset(size.width - 8, at),
        Paint()
          ..color = Tone.accent.color
          ..strokeWidth = 2,
      );
      _text(limit.label).paint(canvas, Offset(10, at - labelHeight - 3));
    }
    for (final (index, line) in chart.lines.indexed) {
      _drawLine(canvas, line, index, x, y);
    }
  }

  void _drawLine(
    Canvas canvas,
    ChartLine line,
    int index,
    double Function(int) x,
    double Function(double) y,
  ) {
    final points = [
      for (final (place, value) in line.values.indexed)
        if (value != null) (place, Offset(x(place), y(value))),
    ];
    final color = line.series.tone.color;
    canvas.drawPath(
      Path()..addPolygon([for (final (_, point) in points) point], false),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeJoin = StrokeJoin.round,
    );
    if (line.values.length > _mostLabels) return;
    for (final (place, point) in points) {
      final reach = place == chart.selected ? 5.5 : 3.4;
      final paint = Paint()..color = color;
      switch (index % 3) {
        case 0:
          canvas.drawCircle(point, reach, paint);
        case 1:
          canvas.drawRect(Rect.fromCircle(center: point, radius: reach), paint);
        case _:
          final r = reach + 1.5;
          canvas.drawPath(
            Path()..addPolygon([
              point.translate(0, -r),
              point.translate(r, 0),
              point.translate(0, r),
              point.translate(-r, 0),
            ], true),
            paint,
          );
      }
    }
  }

  void _write(
    Canvas canvas,
    Size size,
    String text,
    double x,
    double y,
    int place,
  ) {
    final painter = _text(text, isStrong: place == chart.selected);
    final left = (x - painter.width / 2).clamp(0.0, size.width - painter.width);
    painter.paint(canvas, Offset(left, y));
  }

  TextPainter _text(String text, {bool isStrong = false}) => TextPainter(
    text: TextSpan(
      text: text,
      style: styleOf(
        TextRole.mark,
        tone: isStrong ? Tone.ink : Tone.inkSoft,
        emphasis: isStrong ? TextEmphasis.strong : TextEmphasis.regular,
      ),
    ),
    textScaler: scaler,
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  bool shouldRepaint(_Plot old) => old.chart != chart || old.scaler != scaler;
}
