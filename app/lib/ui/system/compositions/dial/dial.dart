import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../foundations/motion/motion.dart';
import '../../foundations/layout/responsive.dart';
import '../../foundations/tokens/tokens.dart';
import '../../primitives/role_text/role_text.dart';

/// A ruler that slides under a fixed mark to choose one of a few stops.
///
/// Moving the finger away from the dial makes it turn more slowly.
class Dial extends StatefulWidget {
  const Dial({
    super.key,
    required this.label,
    required this.stops,
    required this.selected,
    required this.onChanged,
    this.stopsInView = 4,
  });

  final String label;
  final List<String> stops;

  /// The stop to rest at. A change from outside turns the dial there.
  final int selected;

  /// Reports every place in between, while the dial turns.
  final ValueChanged<double> onChanged;

  /// How many stops fit into the width of the dial.
  final double stopsInView;

  @override
  State<Dial> createState() => _DialState();
}

class _DialState extends State<Dial> with SingleTickerProviderStateMixin {
  late final AnimationController _place;
  late int _stop;
  Offset? _start;

  /// Pixels between two stops.
  double _gap = 1;

  /// Set while the dial follows a choice that was made elsewhere.
  bool _isFollowing = false;

  int get _last => widget.stops.length - 1;

  @override
  void initState() {
    super.initState();
    _stop = widget.selected;
    _place = AnimationController.unbounded(vsync: this, value: _stop.toDouble())
      ..addListener(_report);
  }

  @override
  void didUpdateWidget(Dial old) {
    super.didUpdateWidget(old);
    if (widget.selected == _stop || _start != null) return;
    _isFollowing = true;
    _stop = widget.selected;
    _springTo(_stop);
  }

  @override
  void dispose() {
    _place.dispose();
    super.dispose();
  }

  void _report() {
    if (_isFollowing) return;
    final value = _place.value.clamp(0.0, _last.toDouble());
    final stop = value.round();
    if (stop != _stop) {
      _stop = stop;
      HapticFeedback.selectionClick();
    }
    widget.onChanged(value);
  }

  void _turnTo(int stop, {double velocity = 0}) {
    _isFollowing = false;
    _springTo(stop, velocity: velocity);
  }

  void _springTo(int stop, {double velocity = 0}) => springTo(
    _place,
    stop.clamp(0, _last).toDouble(),
    spring: Spring.gentle,
    calm: isCalm(context),
    velocity: velocity,
  );

  void _drag(DragUpdateDetails details) {
    final away = (details.localPosition.dy - _start!.dy).abs();
    final speed = away > 110
        ? 0.12
        : away > 54
        ? 0.4
        : 1.0;
    _place.value = (_place.value - details.delta.dx / _gap * speed).clamp(
      0.0,
      _last.toDouble(),
    );
  }

  void _letGo(DragEndDetails details) {
    _start = null;
    final speed = -(details.primaryVelocity ?? 0) / _gap;
    _turnTo((_place.value + speed * 0.12).round(), velocity: speed);
  }

  void _tap(TapUpDetails details, double width) => _turnTo(
    (_place.value + (details.localPosition.dx - width / 2) / _gap).round(),
  );

  @override
  Widget build(BuildContext context) => Semantics(
    slider: true,
    label: widget.label,
    value: widget.stops[widget.selected],
    increasedValue: widget.stops[min(widget.selected + 1, _last)],
    decreasedValue: widget.stops[max(widget.selected - 1, 0)],
    onIncrease: () => _turnTo(widget.selected + 1),
    onDecrease: () => _turnTo(widget.selected - 1),
    child: LayoutBuilder(
      builder: (context, constraints) {
        _gap = constraints.maxWidth / widget.stopsInView;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onHorizontalDragStart: (details) {
            _place.stop();
            _isFollowing = false;
            _start = details.localPosition;
          },
          onHorizontalDragUpdate: _drag,
          onHorizontalDragEnd: _letGo,
          onTapUp: (details) => _tap(details, constraints.maxWidth),
          child: CustomPaint(
            size: Size(
              constraints.maxWidth,
              drawingScaler(context).scale(Extent.dial.pixels),
            ),
            painter: _Ruler(_place, widget.stops, _gap, drawingScaler(context)),
          ),
        );
      },
    ),
  );
}

class _Ruler extends CustomPainter {
  _Ruler(this.place, this.stops, this.gap, this.scaler) : super(repaint: place);

  final Animation<double> place;
  final List<String> stops;
  final double gap;
  final TextScaler scaler;

  static const _parts = 12;
  static const _markWidth = 3.4;
  static const _markHeight = 30.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final center = size.width / 2;
    for (var i = 0; i <= (stops.length - 1) * _parts; i++) {
      final x = (i / _parts - place.value) * gap;
      final strength = 1 - min(1.0, x.abs() / (size.width * 0.55));
      if (strength <= 0) continue;
      final isStop = i % _parts == 0;
      final near = max(0.0, 1 - x.abs() / 40);
      final length =
          (isStop
              ? 17
              : i % 3 == 0
              ? 11
              : 7) +
          near * 5;
      final opacity = 0.15 + strength * 0.85;
      canvas.drawRect(
        Rect.fromLTWH(center + x - 0.6, 8, 1.3, length),
        Paint()..color = Tone.ink.color.withValues(alpha: opacity),
      );
      if (!isStop) continue;
      final style = styleOf(
        TextRole.label,
        emphasis: near > 0.5 ? TextEmphasis.strong : TextEmphasis.regular,
      );
      final text = TextPainter(
        text: TextSpan(
          text: stops[i ~/ _parts],
          style: style.copyWith(
            color: Tone.ink.color.withValues(alpha: opacity),
          ),
        ),
        textScaler: scaler,
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, Offset(center + x - text.width / 2, 37));
    }
    canvas.drawRect(
      Rect.fromLTWH(center - _markWidth / 2, 2, _markWidth, _markHeight),
      Paint()..color = Tone.accent.color,
    );
  }

  @override
  bool shouldRepaint(_Ruler old) =>
      old.stops != stops || old.gap != gap || old.scaler != scaler;
}
