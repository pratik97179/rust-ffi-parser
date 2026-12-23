import 'dart:math';
import 'dart:ui';

import 'scene_camera.dart';
import 'scene_group.dart';

/// The tag of the nearest box under [point].
Object? pickTag(Iterable<SceneGroup> groups, Offset point, Projection view) {
  // Small blocks are easier to hit with a little extra room.
  const room = 0.06;
  final (dx, dy, dz) = view.rayThrough(point);
  final eye = [view.eyeX, view.eyeY, view.eyeZ];
  final direction = [dx, dy, dz];
  var nearest = double.infinity;
  Object? hit;
  for (final group in groups) {
    for (var i = 0; i < group.boxes.length; i++) {
      if (group.boxes[i].tag == null) continue;
      final o = i * SceneGroup.stride;
      var enter = 0.0;
      var leave = nearest;
      for (var j = 0; j < 3; j++) {
        final half = group.now[o + 3 + j] / 2 + room;
        final a = (group.now[o + j] - half - eye[j]) / direction[j];
        final b = (group.now[o + j] + half - eye[j]) / direction[j];
        enter = max(enter, min(a, b));
        leave = min(leave, max(a, b));
      }
      if (enter <= leave && enter < nearest) {
        nearest = enter;
        hit = group.boxes[i].tag;
      }
    }
  }
  return hit;
}
