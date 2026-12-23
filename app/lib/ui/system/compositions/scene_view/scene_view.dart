import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../foundations/motion/motion.dart';
import '../../foundations/scene/scene_box.dart';
import '../../foundations/scene/scene_camera.dart';
import '../../foundations/scene/scene_controller.dart';
import '../../foundations/scene/scene_painter.dart';
import '../../foundations/scene/scene_picker.dart';
import '../../foundations/layout/responsive.dart';
import '../../foundations/tokens/tokens.dart';
import '../../primitives/role_text/role_text.dart';

/// Shows a scene. Drag to turn it, tap a block to pick it.
///
/// Frames are only drawn while something moves.
class SceneView extends StatefulWidget {
  const SceneView({
    super.key,
    required this.controller,
    required this.description,
    required this.onPicked,
    this.onPinch,
    this.onFrame,
  });

  final SceneController controller;

  /// Read aloud in place of the picture.
  final String description;

  /// Reports the tag of the box that was tapped.
  final ValueChanged<Object> onPicked;

  /// Reports how much two fingers moved apart since they touched, where 1
  /// means that they doubled their distance.
  final void Function(double amount, {required bool isStart})? onPinch;

  /// Called before every frame. Returns whether it needs another one.
  final bool Function(double seconds)? onFrame;

  @override
  State<SceneView> createState() => _SceneViewState();
}

class _SceneViewState extends State<SceneView>
    with SingleTickerProviderStateMixin {
  // How far the view turns for each pixel.
  static const _yawRate = 0.0075;
  static const _pitchRate = 0.006;
  static const _mostTexts = 400;

  late final Ticker _ticker = createTicker(_tick);
  final _texts = <(String, SceneTagLook), TextPainter>{};
  TextScaler _scaler = TextScaler.noScaling;
  Duration _last = Duration.zero;
  bool _isPinching = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_wake);
    WidgetsBinding.instance.addPostFrameCallback((_) => _wake());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    widget.controller.calm = isCalm(context);
    final scaler = drawingScaler(context);
    if (scaler != _scaler) {
      _scaler = scaler;
      _forgetTexts();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_wake);
    _ticker.dispose();
    _forgetTexts();
    super.dispose();
  }

  void _forgetTexts() {
    for (final text in _texts.values) {
      text.dispose();
    }
    _texts.clear();
  }

  void _wake() {
    if (!mounted || _ticker.isActive || !widget.controller.isMoving) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _tick(Duration now) {
    final seconds = _last == Duration.zero
        ? 1 / 60
        : (now - _last).inMicroseconds / 1e6;
    _last = now;
    final isBusy = widget.onFrame?.call(seconds) ?? false;
    final isMoving = widget.controller.step(seconds);
    if (!isMoving && !isBusy) _ticker.stop();
  }

  void _start(ScaleStartDetails details) {
    _isPinching = details.pointerCount > 1;
    if (_isPinching) widget.onPinch?.call(0, isStart: true);
  }

  void _update(ScaleUpdateDetails details) {
    if (_isPinching) {
      widget.onPinch?.call(log(details.scale) / ln2, isStart: false);
      return;
    }
    if (details.pointerCount > 1) return;
    final delta = details.focalPointDelta;
    widget.controller.turn(-delta.dx * _yawRate, delta.dy * _pitchRate);
  }

  void _end(ScaleEndDetails details) {
    if (_isPinching) return;
    final speed = details.velocity.pixelsPerSecond.dx;
    widget.controller.release((-speed * _yawRate).clamp(-6, 6));
  }

  void _tap(TapUpDetails details) {
    final view = Projection(
      widget.controller.camera,
      context.size!,
      widget.controller.frame,
    );
    final tag = pickTag(widget.controller.groups, details.localPosition, view);
    if (tag == null) return;
    HapticFeedback.selectionClick();
    widget.onPicked(tag);
  }

  void _paintTags(Canvas canvas, Projection view) {
    final chips = <Rect>[];
    for (final tag in widget.controller.tags) {
      final text = _textOf(tag);
      view.project(tag.x, tag.y, tag.z);
      if (view.px < -40 || view.px > view.size.width + 40) continue;
      if (view.py < widget.controller.frame.top) continue;
      final isInside =
          tag.look == SceneTagLook.glyph || tag.look == SceneTagLook.mark;
      final isChip = tag.look == SceneTagLook.chip;
      const padding = EdgeInsets.symmetric(horizontal: 8, vertical: 4);
      final width = text.width + (isChip ? padding.horizontal : 0);
      final height = text.height + (isChip ? padding.vertical : 0);
      // Tags stay on the screen. Text on a block stays on its block.
      final left = isInside
          ? view.px - width / 2
          : (view.px - width / 2).clamp(6.0, view.size.width - width - 6);
      var box =
          Offset(left, view.py - height * (isInside ? 0.5 : 1)) &
          Size(width, height);
      if (isChip) {
        // Chips stack up instead of hiding each other.
        for (final other in chips) {
          if (!box.overlaps(other)) continue;
          box = box.translate(0, other.top - box.bottom - 2);
        }
        chips.add(box);
        canvas.drawRRect(
          RRect.fromRectAndRadius(box, Radius.circular(Round.tag.pixels)),
          Paint()..color = Tone.ink.color,
        );
      }
      text.paint(canvas, isChip ? box.topLeft + padding.topLeft : box.topLeft);
    }
  }

  TextPainter _textOf(SceneTag tag) {
    // Long sessions show many different values.
    if (_texts.length > _mostTexts) _forgetTexts();
    return _texts.putIfAbsent(
      (tag.text, tag.look),
      () => TextPainter(
        text: TextSpan(
          text: tag.text,
          style: switch (tag.look) {
            SceneTagLook.plain => styleOf(TextRole.tag),
            SceneTagLook.large => styleOf(TextRole.tagLarge),
            SceneTagLook.chip => styleOf(TextRole.tag, tone: Tone.room),
            SceneTagLook.mark => styleOf(TextRole.mark, tone: Tone.inkInverse),
            SceneTagLook.glyph => styleOf(
              TextRole.glyph,
              tone: Tone.inkInverse,
            ),
          },
        ),
        textAlign: TextAlign.center,
        textScaler: _scaler,
        textDirection: TextDirection.ltr,
      )..layout(),
    );
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.description,
    image: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onScaleStart: _start,
      onScaleUpdate: _update,
      onScaleEnd: _end,
      onTapUp: _tap,
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: ScenePainter(
            controller: widget.controller,
            background: Tone.room.color,
            tagPainter: _paintTags,
          ),
        ),
      ),
    ),
  );
}
