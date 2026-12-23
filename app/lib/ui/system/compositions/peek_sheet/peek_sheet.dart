import 'dart:math';

import 'package:flutter/widgets.dart';

import '../../foundations/motion/motion.dart';
import '../../foundations/layout/responsive.dart';
import '../../foundations/tokens/tokens.dart';

/// A sheet over a scene. Closed, it shows the first part of its content. Open,
/// it is as tall as the content, or scrolls when there is no room for that.
class PeekSheet extends StatefulWidget {
  const PeekSheet({
    super.key,
    required this.page,
    required this.topGap,
    required this.bottomGap,
    required this.onRest,
    required this.child,
  });

  /// Names the content. Another page starts closed.
  final Object page;

  /// Space that always stays free above and below.
  final double topGap;
  final double bottomGap;

  /// Reports where the top of the closed sheet is, so that the scene can move
  /// out of its way.
  final ValueChanged<double> onRest;

  final Widget child;

  @override
  State<PeekSheet> createState() => _PeekSheetState();
}

class _PeekSheetState extends State<PeekSheet>
    with SingleTickerProviderStateMixin {
  static const _handleHeight = 18.0;

  /// The closed sheet leaves most of the screen to the scene.
  static const _mostClosed = 0.34;

  late final _top = AnimationController.unbounded(vsync: this);
  final _scroll = ScrollController();
  double _height = 0;
  double _content = 0;

  /// The height of the [SheetLead], if the page has one.
  double? _lead;
  bool _isOpen = false;
  bool _isPlaced = false;

  double get _room => _height - widget.bottomGap - _handleHeight;
  double get _closedTop {
    final lead = min(_lead ?? _content, _content);
    return _room - min(lead, _height * _mostClosed);
  }

  double get _openTop =>
      (_room - _content).clamp(widget.topGap, double.infinity);
  bool get _canOpen => _closedTop - _openTop > 6;

  @override
  void dispose() {
    _top.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(PeekSheet old) {
    super.didUpdateWidget(old);
    if (old.page != widget.page) {
      _isOpen = false;
      _lead = null;
      _settle();
    }
    if (old.topGap != widget.topGap || old.bottomGap != widget.bottomGap) {
      _settle();
    }
  }

  void _resize(double height) {
    if (height == _height) return;
    _height = height;
    _settle();
  }

  void _settle({double? velocity}) {
    // Sizes arrive during layout, and moving needs a new frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _height == 0 || _content == 0) return;
      if (!_canOpen && _isOpen) setState(() => _isOpen = false);
      if (!_isOpen && _scroll.hasClients) _scroll.jumpTo(0);
      springTo(
        _top,
        _isOpen ? _openTop : _closedTop,
        spring: Spring.liquid,
        calm: !_isPlaced || isCalm(context),
        velocity: velocity,
      );
      if (!_isPlaced) setState(() => _isPlaced = true);
      widget.onRest(_closedTop);
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  void _setOpen(bool value, {double? velocity}) {
    setState(() => _isOpen = value && _canOpen);
    _settle(velocity: velocity);
  }

  void _drag(DragUpdateDetails details) {
    final next = _top.value + details.delta.dy;
    final isPast = next < _openTop || next > _closedTop;
    _top.value += details.delta.dy * (isPast ? 0.25 : 1);
  }

  void _letGo(DragEndDetails details) {
    final speed = details.primaryVelocity ?? 0;
    final end = _top.value + speed * 0.18;
    _setOpen(
      (end - _openTop).abs() < (end - _closedTop).abs(),
      velocity: speed,
    );
  }

  /// Pulling the open content down past its start closes the sheet.
  bool _onOverscroll(OverscrollNotification notification) {
    if (_isOpen && notification.overscroll < -4) _setOpen(false);
    return false;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final height = constraints.maxHeight;
      _resize(height);
      final isScrolling = _isOpen && _openTop <= widget.topGap;
      return AnimatedBuilder(
        animation: _top,
        builder: (context, child) => Visibility.maintain(
          visible: _isPlaced,
          child: Transform.translate(
            offset: Offset(0, _top.value),
            child: child,
          ),
        ),
        child: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            height: height - widget.topGap,
            child: GestureDetector(
              onVerticalDragUpdate: isScrolling ? null : _drag,
              onVerticalDragEnd: isScrolling ? null : _letGo,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Tone.sheet.color,
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(Round.sheet.pixels),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Tone.ink.color.withValues(alpha: 0.1),
                      offset: const Offset(0, -8),
                      blurRadius: 30,
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    _handle(),
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(bottom: widget.bottomGap),
                        child: NotificationListener<OverscrollNotification>(
                          onNotification: _onOverscroll,
                          child: SingleChildScrollView(
                            controller: _scroll,
                            physics: isScrolling
                                ? const ClampingScrollPhysics()
                                : const NeverScrollableScrollPhysics(),
                            padding: EdgeInsets.symmetric(
                              horizontal: Space.edge.pixels,
                            ),
                            child: Measured(
                              onSize: (size) {
                                _content = size.height;
                                _settle();
                              },
                              child: _Fold(
                                onHeight: (height) {
                                  _lead = height;
                                  _settle();
                                },
                                child: KeyedSubtree(
                                  key: ValueKey(widget.page),
                                  child: widget.child,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _handle() => Semantics(
    button: true,
    label: _isOpen ? 'Show less' : 'Show more',
    onTap: () => _setOpen(!_isOpen),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: () => _setOpen(!_isOpen),
      onVerticalDragUpdate: _drag,
      onVerticalDragEnd: _letGo,
      child: SizedBox(
        height: _handleHeight,
        width: double.infinity,
        child: Center(
          child: Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: Tone.handle.color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The part of the content that the closed sheet shows.
class SheetLead extends StatelessWidget {
  const SheetLead({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final fold = context.dependOnInheritedWidgetOfExactType<_Fold>();
    if (fold == null) return child;
    return Measured(onSize: (size) => fold.onHeight(size.height), child: child);
  }
}

class _Fold extends InheritedWidget {
  const _Fold({required this.onHeight, required super.child});

  final ValueChanged<double> onHeight;

  @override
  bool updateShouldNotify(_Fold old) => false;
}
