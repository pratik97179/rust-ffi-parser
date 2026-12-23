import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'scene_camera.dart';
import 'scene_group.dart';

/// Joins a color, how bright its side is, and an opacity into one number.
int packColor(double r, double g, double b, double light, double opacity) {
  int channel(double value) => (value * 255).round().clamp(0, 255);
  return channel(opacity) << 24 |
      channel(r * light) << 16 |
      channel(g * light) << 8 |
      channel(b * light);
}

/// A box that is on the screen, with its present size and place.
class VisibleBox {
  VisibleBox._(this._now, this._at, this.tier, this.on, this.distance);

  static VisibleBox? read(SceneGroup group, int index, Projection view) {
    final now = group.now;
    final o = index * SceneGroup.stride;
    if (now[o + 3] <= 0.001 || now[o + 5] <= 0.001 || now[o + 9] < 0.01) {
      return null;
    }
    final unit = view.project(now[o], now[o + 1], now[o + 2]);
    final reach = (now[o + 3] + now[o + 4] + now[o + 5]) * unit;
    if (view.px < -reach || view.px > view.size.width + reach) return null;
    if (view.py < -reach || view.py > view.size.height + reach) return null;
    final box = index < group.boxes.length ? group.boxes[index] : null;
    final dx = now[o] - view.eyeX, dz = now[o + 2] - view.eyeZ;
    return VisibleBox._(now, o, box?.tier ?? 1, box?.on, dx * dx + dz * dz);
  }

  final Float32List _now;
  final int _at;
  final int tier;
  final int? on;

  /// Squared distance from the eye along the ground.
  final double distance;

  double get x => _now[_at];
  double get y => _now[_at + 1];
  double get z => _now[_at + 2];
  double get width => _now[_at + 3];
  double get height => max(0.001, _now[_at + 4]);
  double get depth => _now[_at + 5];
  double get opacity => _now[_at + 9];

  int color(double light) =>
      packColor(_now[_at + 6], _now[_at + 7], _now[_at + 8], light, opacity);
}

/// Triangles for one picture. Its memory is reused for the next one.
class SceneMesh {
  // How bright each side is under the fixed light.
  static const _top = 1.02, _front = 0.75, _left = 0.68, _dark = 0.54;
  static const _edge = 0.14;
  static const _widestEdge = 0.05;

  var _points = Float32List(4096);
  var _colors = Int32List(2048);
  var _indices = Uint16List(6144);
  int _pointCount = 0;
  int _indexCount = 0;

  void clear() => _pointCount = _indexCount = 0;

  ui.Vertices build() => ui.Vertices.raw(
    ui.VertexMode.triangles,
    Float32List.sublistView(_points, 0, _pointCount * 2),
    colors: Int32List.sublistView(_colors, 0, _pointCount),
    indices: Uint16List.sublistView(_indices, 0, _indexCount),
  );

  /// The eight projected corners of a box. Bit 0 of the index stands for the
  /// right side, bit 1 for the top and bit 2 for the front.
  final _corners = Float64List(16);

  /// Adds the sides that face the eye. Each has a thin bright edge, which makes
  /// the box look slightly rounded.
  ///
  /// With [isPlain], only the top has that edge.
  void addBox(VisibleBox box, Projection view, {required bool isPlain}) {
    final width = box.width, height = box.height, depth = box.depth;
    final x0 = box.x - width / 2, x1 = x0 + width;
    final y0 = box.y - height / 2, y1 = y0 + height;
    final z0 = box.z - depth / 2, z1 = z0 + depth;
    var unit = 0.0;
    for (var i = 0; i < 8; i++) {
      unit = view.project(
        i & 1 == 0 ? x0 : x1,
        i & 2 == 0 ? y0 : y1,
        i & 4 == 0 ? z0 : z1,
      );
      _corners
        ..[i * 2] = view.px
        ..[i * 2 + 1] = view.py;
    }
    final edge = min(_widestEdge, min(width, min(height, depth)) * 0.16);
    final inset = edge * unit > 0.5 ? edge : 0.0;
    final u = inset / width, w = inset / depth;
    final v = isPlain ? 0.0 : inset / height;
    final sideU = isPlain ? 0.0 : u, sideW = isPlain ? 0.0 : w;

    if (view.eyeX > x1) _side(box, _dark, 1, 3, 7, 5, v, sideW);
    if (view.eyeX < x0) _side(box, _left, 0, 2, 6, 4, v, sideW);
    if (view.eyeZ > z1) _side(box, _front, 4, 6, 7, 5, v, sideU);
    if (view.eyeZ < z0) _side(box, _dark, 0, 2, 3, 1, v, sideU);
    if (view.eyeY > y1) _side(box, _top, 2, 3, 7, 6, u, w);
  }

  /// Adds the side between four corners, given in order. [first] is the width
  /// of the bright edge as a share of the way from [a] to [b], and [second]
  /// from [a] to [d].
  void _side(
    VisibleBox box,
    double light,
    int a,
    int b,
    int c,
    int d,
    double first,
    double second,
  ) {
    if (first > 0) {
      _reserve();
      _add(_corners[a * 2], _corners[a * 2 + 1]);
      _add(_corners[b * 2], _corners[b * 2 + 1]);
      _add(_corners[c * 2], _corners[c * 2 + 1]);
      _add(_corners[d * 2], _corners[d * 2 + 1]);
      _quad(box.color(light + _edge));
    }
    _reserve();
    _addInside(a, b, d, first, second);
    _addInside(b, a, c, first, second);
    _addInside(c, d, b, first, second);
    _addInside(d, c, a, first, second);
    _quad(box.color(light));
  }

  /// Adds the point that lies a little way from one corner towards both of its
  /// neighbors. Sides are small, so perspective makes no visible difference.
  void _addInside(int from, int one, int other, double first, double second) {
    final x = _corners[from * 2], y = _corners[from * 2 + 1];
    _add(
      x + (_corners[one * 2] - x) * first + (_corners[other * 2] - x) * second,
      y +
          (_corners[one * 2 + 1] - y) * first +
          (_corners[other * 2 + 1] - y) * second,
    );
  }

  void _add(double x, double y) {
    _points[_pointCount * 2] = x;
    _points[_pointCount * 2 + 1] = y;
    _pointCount++;
  }

  void addPolygon(List<Offset> points, int color) {
    for (final point in points) {
      addPoint(point.dx, point.dy);
    }
    closePolygon(points.length, color);
  }

  /// Adds a corner of the polygon that [closePolygon] finishes.
  void addPoint(double x, double y) {
    _reserve();
    _add(x, y);
  }

  /// Fills the outline that the last [count] points form.
  void closePolygon(int count, int color) {
    final first = _pointCount - count;
    _colors.fillRange(first, _pointCount, color);
    for (var i = 1; i < count - 1; i++) {
      _triangle(first, first + i, first + i + 1);
    }
  }

  /// Fills the space between two outlines, from one color to the other.
  void addRing(
    List<Offset> inner,
    int innerColor,
    List<Offset> outer,
    int outerColor,
  ) {
    for (var i = 0; i < inner.length; i++) {
      final next = (i + 1) % inner.length;
      final first = _pointCount;
      _reserve();
      for (final (point, color) in [
        (inner[i], innerColor),
        (inner[next], innerColor),
        (outer[next], outerColor),
        (outer[i], outerColor),
      ]) {
        _points[_pointCount * 2] = point.dx;
        _points[_pointCount * 2 + 1] = point.dy;
        _colors[_pointCount++] = color;
      }
      _triangle(first, first + 1, first + 2);
      _triangle(first, first + 2, first + 3);
    }
  }

  /// Joins the last four corners.
  void _quad(int color) {
    final first = _pointCount - 4;
    _colors.fillRange(first, _pointCount, color);
    _triangle(first, first + 1, first + 2);
    _triangle(first, first + 2, first + 3);
  }

  void _triangle(int a, int b, int c) {
    _indices
      ..[_indexCount] = a
      ..[_indexCount + 1] = b
      ..[_indexCount + 2] = c;
    _indexCount += 3;
  }

  void _reserve() {
    if (_pointCount + 8 <= _colors.length) return;
    final size = _colors.length * 2;
    _points = Float32List(size * 2)..setAll(0, _points);
    _colors = Int32List(size)..setAll(0, _colors);
    _indices = Uint16List(size * 3)..setAll(0, _indices);
  }
}
