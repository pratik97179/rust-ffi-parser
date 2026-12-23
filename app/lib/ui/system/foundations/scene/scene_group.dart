import 'dart:typed_data';

import 'scene_box.dart';

/// Boxes that are laid out together. A box keeps its index, so a new layout
/// moves the same boxes instead of replacing them.
class SceneGroup {
  static const stride = 10;

  var boxes = <SceneBox>[];

  /// Center, size, color and opacity of each box: now, wanted and speed.
  var now = Float32List(0);
  var goal = Float32List(0);
  var speed = Float32List(0);
  var wait = Float32List(0);
  var jumping = Uint8List(0);

  /// The number of boxes to draw, including those that are shrinking away.
  int length = 0;

  /// Makes room for [count] boxes and keeps those that are there.
  void grow(int count) {
    if (count <= wait.length) return;
    now = Float32List(count * stride)..setAll(0, now);
    goal = Float32List(count * stride)..setAll(0, goal);
    speed = Float32List(count * stride)..setAll(0, speed);
    wait = Float32List(count)..setAll(0, wait);
    jumping = Uint8List(count)..setAll(0, jumping);
  }
}
