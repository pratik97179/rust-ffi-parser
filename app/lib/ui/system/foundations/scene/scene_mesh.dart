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

  /// Adds the sides that face the eye. Each has a thin bright edge, which makes
  /// the box look slightly rounded.
  void addBox(VisibleBox box, Projection view) {
    final x0 = box.x - box.width / 2, x1 = box.x + box.width / 2;
    final y0 = box.y - box.height / 2, y1 = box.y + box.height / 2;
    final z0 = box.z - box.depth / 2, z1 = box.z + box.depth / 2;
    final edge = min(
      _widestEdge,
      min(box.width, min(box.height, box.depth)) * 0.16,
    );
    final unit = view.project(box.x, box.y, box.z);
    final layers = edge * unit > 0.5 ? 2 : 1;

    void side(double light, void Function(double inset) corners) {
      if (layers == 2) {
        corners(0);
        _quad(box.color(light + _edge));
      }
      corners(layers == 2 ? edge : 0);
      _quad(box.color(light));
    }

    void flatX(double x, double e) {
      _corner(view, x, y0 + e, z0 + e);
      _corner(view, x, y1 - e, z0 + e);
      _corner(view, x, y1 - e, z1 - e);
      _corner(view, x, y0 + e, z1 - e);
    }

    void flatZ(double z, double e) {
      _corner(view, x0 + e, y0 + e, z);
      _corner(view, x0 + e, y1 - e, z);
      _corner(view, x1 - e, y1 - e, z);
      _corner(view, x1 - e, y0 + e, z);
    }

    if (view.eyeX > x1) side(_dark, (e) => flatX(x1, e));
    if (view.eyeX < x0) side(_left, (e) => flatX(x0, e));
    if (view.eyeZ > z1) side(_front, (e) => flatZ(z1, e));
    if (view.eyeZ < z0) side(_dark, (e) => flatZ(z0, e));
    if (view.eyeY > y1) {
      side(_top, (e) {
        _corner(view, x0 + e, y1, z0 + e);
        _corner(view, x1 - e, y1, z0 + e);
        _corner(view, x1 - e, y1, z1 - e);
        _corner(view, x0 + e, y1, z1 - e);
      });
    }
  }

  void addPolygon(List<Offset> points, int color) {
    final first = _pointCount;
    for (final point in points) {
      _reserve();
      _points[_pointCount * 2] = point.dx;
      _points[_pointCount * 2 + 1] = point.dy;
      _colors[_pointCount++] = color;
    }
    for (var i = 1; i < points.length - 1; i++) {
      _triangle(first, first + i, first + i + 1);
    }
  }

  void _corner(Projection view, double x, double y, double z) {
    _reserve();
    view.project(x, y, z);
    _points[_pointCount * 2] = view.px;
    _points[_pointCount * 2 + 1] = view.py;
    _pointCount++;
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
