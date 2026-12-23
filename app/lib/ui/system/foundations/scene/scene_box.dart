import 'dart:ui';

/// One block in a scene. [y] is its underside.
class SceneBox {
  const SceneBox({
    required this.x,
    required this.y,
    required this.z,
    required this.width,
    required this.height,
    required this.depth,
    required this.color,
    this.opacity = 1,
    this.tier = 0,
    this.on,
    this.tag,
  });

  final double x;
  final double y;
  final double z;
  final double width;
  final double height;
  final double depth;
  final Color color;
  final double opacity;

  /// Boxes in a higher tier are drawn over those in a lower one. Boxes that
  /// stand on another box need a higher tier than that box.
  final int tier;

  /// The index, within the same group, of the box that this one stands on. The
  /// shadow falls there. Without it, the shadow falls on the ground.
  final int? on;

  /// Given back when this box is tapped. Boxes without a tag ignore taps.
  final Object? tag;
}

/// [mark] and [glyph] are light, because they are written on a block.
enum SceneTagLook { plain, large, chip, mark, glyph }

/// Text that follows a point in a scene.
class SceneTag {
  const SceneTag({
    required this.x,
    required this.y,
    required this.z,
    required this.text,
    this.look = SceneTagLook.plain,
  });

  final double x;
  final double y;
  final double z;
  final String text;
  final SceneTagLook look;
}
