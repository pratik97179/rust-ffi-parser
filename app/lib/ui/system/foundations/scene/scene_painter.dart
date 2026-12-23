import 'dart:math';

import 'package:flutter/rendering.dart';

import '../tokens/tokens.dart';
import 'scene_camera.dart';
import 'scene_controller.dart';
import 'scene_group.dart';
import 'scene_mesh.dart';

/// Draws the boxes of a scene as shaded triangles.
///
/// It uses the normal canvas, because Flutter's own 3D interface does not work
/// on every phone. Boxes are drawn from back to front within each tier.
class ScenePainter extends CustomPainter {
  ScenePainter({
    required this.controller,
    required this.background,
    required this.tagPainter,
  }) : super(repaint: controller);

  final SceneController controller;
  final Color background;

  /// Draws the text that follows the scene, on top of the boxes.
  final void Function(Canvas canvas, Projection view) tagPainter;

  final _mesh = SceneMesh();
  final _ground = SceneMesh();

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..drawColor(background, BlendMode.src);
    if (size.isEmpty || controller.frame.isEmpty) return;
    final camera = controller.camera;
    final view = Projection(camera, size, controller.frame);
    final shadows = <List<Offset>>[];
    _mesh.clear();
    for (final group in controller.groups) {
      _addGroup(group, view, shadows, camera.x);
    }
    _drawGround(canvas, shadows);
    canvas.drawVertices(_mesh.build(), BlendMode.dst, Paint());
    tagPainter(canvas, view);
  }

  void _addGroup(
    SceneGroup group,
    Projection view,
    List<List<Offset>> ground,
    double center,
  ) {
    final visible = <VisibleBox>[];
    for (var i = 0; i < group.length; i++) {
      final x = group.now[i * SceneGroup.stride];
      if ((x - center).abs() > controller.reach) continue;
      final box = VisibleBox.read(group, i, view);
      if (box != null) visible.add(box);
    }
    visible.sort((a, b) {
      final tier = a.tier.compareTo(b.tier);
      return tier != 0 ? tier : b.distance.compareTo(a.distance);
    });
    for (var i = 0; i < visible.length;) {
      var end = i;
      while (end < visible.length && visible[end].tier == visible[i].tier) {
        end++;
      }
      for (var j = i; j < end; j++) {
        _addShadow(group, visible[j], view, ground);
      }
      for (var j = i; j < end; j++) {
        _mesh.addBox(visible[j], view, isPlain: visible.length > _crowd);
      }
      i = end;
    }
  }

  /// Groups with more boxes than this are drawn with less detail.
  static const _crowd = 300;

  static const _groundLevel = -1.0;

  // How far the soft edge of a shadow reaches in and out, in pixels.
  static const _softInside = 5.0;
  static const _softOutside = 11.0;

  /// Draws shadows with a soft edge that fades into the background. A blur
  /// would look the same, but takes slow phones longer than all the blocks.
  void _drawGround(Canvas canvas, List<List<Offset>> shadows) {
    final dark = Color.lerp(
      background,
      Tone.shade.color,
      _shadowStrength,
    )!.toARGB32();
    final light = background.toARGB32();
    _ground.clear();
    final cores = <List<Offset>>[];
    for (final shadow in shadows) {
      final center =
          shadow.reduce((sum, point) => sum + point) / shadow.length.toDouble();
      List<Offset> grown(double pixels) => [
        for (final point in shadow)
          point + (point - center) / (point - center).distance * pixels,
      ];
      final core = grown(-_softInside);
      _ground.addRing(core, dark, grown(_softOutside), light);
      cores.add(core);
    }
    // Drawn last, so that no fading edge covers another shadow.
    for (final core in cores) {
      _ground.addPolygon(core, dark);
    }
    canvas.drawVertices(_ground.build(), BlendMode.dst, Paint());
  }

  static const _shadowStrength = 0.18;

  /// The light comes from the front left, so shadows fall to the back right.
  static const _shadowRight = 0.42;
  static const _shadowBack = 0.5;

  /// The outline of a shadow has six corners. Each belongs to the lower or
  /// upper end of the box, and to one of its sides.
  static const _outline = [
    (isHigh: false, isRight: false, isFront: true),
    (isHigh: false, isRight: true, isFront: true),
    (isHigh: true, isRight: true, isFront: true),
    (isHigh: true, isRight: true, isFront: false),
    (isHigh: true, isRight: false, isFront: false),
    (isHigh: false, isRight: false, isFront: false),
  ];

  void _addShadow(
    SceneGroup group,
    VisibleBox box,
    Projection view,
    List<List<Offset>> ground,
  ) {
    if (box.opacity < 0.9 || box.height < _leastHeight) return;
    final on = box.on;
    final now = group.now;
    var level = _groundLevel;
    var left = double.negativeInfinity, right = double.infinity;
    var back = double.negativeInfinity, front = double.infinity;
    final f = (on ?? 0) * SceneGroup.stride;
    if (on != null) {
      // A shadow ends where the box below it ends.
      level = now[f + 1] + now[f + 4] / 2;
      left = now[f] - now[f + 3] / 2;
      right = now[f] + now[f + 3] / 2;
      back = now[f + 2] - now[f + 5] / 2;
      front = now[f + 2] + now[f + 5] / 2;
    }
    final halfWidth = box.width / 2, halfDepth = box.depth / 2;
    final low = max(0.0, box.y - box.height / 2 - level);
    final high = max(0.0, box.y + box.height / 2 - level);
    final points = on == null ? <Offset>[] : null;
    for (var i = 0; i < _outline.length; i++) {
      final corner = _outline[i];
      final rise = corner.isHigh ? high : low;
      final x =
          box.x +
          (corner.isRight ? halfWidth : -halfWidth) +
          rise * _shadowRight;
      final z =
          box.z +
          (corner.isFront ? halfDepth : -halfDepth) -
          rise * _shadowBack;
      view.project(
        x < left ? left : (x > right ? right : x),
        level,
        z < back ? back : (z > front ? front : z),
      );
      if (points == null) {
        _mesh.addPoint(view.px, view.py);
      } else {
        points.add(Offset(view.px, view.py));
      }
    }
    if (points != null) {
      ground.add(points);
    } else {
      _mesh.closePolygon(
        _outline.length,
        packColor(now[f + 6], now[f + 7], now[f + 8], 0.74, now[f + 9]),
      );
    }
  }

  /// Boxes lower than this have no shadow that anyone could see.
  static const _leastHeight = 0.07;

  @override
  bool shouldRepaint(ScenePainter old) =>
      old.controller != controller || old.background != background;
}
