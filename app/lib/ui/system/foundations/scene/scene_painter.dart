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

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..drawColor(background, BlendMode.src);
    if (size.isEmpty || controller.frame.isEmpty) return;
    final camera = controller.camera;
    final view = Projection(camera, size, controller.frame);
    final shadow = Path();
    _mesh.clear();
    for (final group in controller.groups) {
      _addGroup(group, view, shadow, camera.x);
    }
    canvas
      ..drawPath(
        shadow,
        Paint()
          ..color = Color.lerp(background, Tone.shade.color, 0.18)!
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      )
      ..drawVertices(_mesh.build(), BlendMode.dst, Paint());
    tagPainter(canvas, view);
  }

  void _addGroup(
    SceneGroup group,
    Projection view,
    Path ground,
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
        _mesh.addBox(visible[j], view);
      }
      i = end;
    }
  }

  static const _groundLevel = -1.0;

  void _addShadow(
    SceneGroup group,
    VisibleBox box,
    Projection view,
    Path ground,
  ) {
    if (box.opacity < 0.9 || box.height < 0.02) return;
    final on = box.on;
    if (on == null) {
      final points = _shadowOf(box, _groundLevel);
      ground.addPolygon([
        for (final (x, z) in points) _at(view, x, _groundLevel, z),
      ], true);
      return;
    }
    const stride = SceneGroup.stride;
    final f = on * stride, now = group.now;
    final level = now[f + 1] + now[f + 4] / 2;
    final halfWidth = now[f + 3] / 2, halfDepth = now[f + 5] / 2;
    // A shadow ends where the box below it ends.
    _mesh.addPolygon([
      for (final (x, z) in _shadowOf(box, level))
        _at(
          view,
          x.clamp(now[f] - halfWidth, now[f] + halfWidth),
          level,
          z.clamp(now[f + 2] - halfDepth, now[f + 2] + halfDepth),
        ),
    ], packColor(now[f + 6], now[f + 7], now[f + 8], 0.74, now[f + 9]));
  }

  static Offset _at(Projection view, double x, double y, double z) {
    view.project(x, y, z);
    return Offset(view.px, view.py);
  }

  /// The outline of a shadow on a level surface. The light comes from the
  /// front left, so shadows fall to the back right.
  static List<(double, double)> _shadowOf(VisibleBox box, double level) {
    const right = 0.42, back = 0.5;
    final low = max(0.0, box.y - box.height / 2 - level);
    final high = max(0.0, box.y + box.height / 2 - level);
    final x0 = box.x - box.width / 2, x1 = box.x + box.width / 2;
    final z0 = box.z - box.depth / 2, z1 = box.z + box.depth / 2;
    return [
      (x0 + low * right, z1 - low * back),
      (x1 + low * right, z1 - low * back),
      (x1 + high * right, z1 - high * back),
      (x1 + high * right, z0 - high * back),
      (x0 + high * right, z0 - high * back),
      (x0 + low * right, z0 - low * back),
    ];
  }

  @override
  bool shouldRepaint(ScenePainter old) =>
      old.controller != controller || old.background != background;
}
