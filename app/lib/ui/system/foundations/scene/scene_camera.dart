import 'dart:math';
import 'dart:ui';

/// Where the camera looks and from where. Angles are in radians.
class CameraPose {
  const CameraPose({
    this.x = 0,
    this.y = 0,
    this.z = 0,
    this.yaw = 0,
    this.pitch = 0,
    this.distance = 40,
  });

  final double x;
  final double y;
  final double z;
  final double yaw;
  final double pitch;
  final double distance;

  CameraPose copyWith({
    double? x,
    double? y,
    double? z,
    double? yaw,
    double? pitch,
    double? distance,
  }) => CameraPose(
    x: x ?? this.x,
    y: y ?? this.y,
    z: z ?? this.z,
    yaw: yaw ?? this.yaw,
    pitch: pitch ?? this.pitch,
    distance: distance ?? this.distance,
  );

  List<double> toList() => [x, y, z, yaw, pitch, distance];

  static CameraPose fromList(List<double> v) => CameraPose(
    x: v[0],
    y: v[1],
    z: v[2],
    yaw: v[3],
    pitch: v[4],
    distance: v[5],
  );
}

/// Turns points in a scene into points on the screen.
class Projection {
  /// Fits the scene into [frame], which is the part of [size] that nothing else
  /// covers.
  Projection(CameraPose pose, this.size, Rect frame)
    : _centerX = frame.center.dx,
      _centerY = frame.center.dy {
    final flat = cos(pose.pitch);
    // From the target to the eye.
    final bx = sin(pose.yaw) * flat;
    final by = sin(pose.pitch);
    final bz = cos(pose.yaw) * flat;
    eyeX = pose.x + bx * pose.distance;
    eyeY = pose.y + by * pose.distance;
    eyeZ = pose.z + bz * pose.distance;
    _backX = bx;
    _backY = by;
    _backZ = bz;
    _rightX = cos(pose.yaw);
    _rightZ = -sin(pose.yaw);
    _upX = by * _rightZ;
    _upY = bz * _rightX - bx * _rightZ;
    _upZ = -by * _rightX;
    _scale =
        min(frame.width / _sceneWidth, frame.height / _sceneHeight) /
        (2 * tan(_halfAngle));
  }

  static const _halfAngle = 0.27;

  // The room that every scene needs, as a share of the height of the view.
  static const _sceneWidth = 0.49;
  static const _sceneHeight = 0.46;

  final Size size;
  final double _centerX;
  final double _centerY;
  late final double eyeX, eyeY, eyeZ;
  late final double _backX, _backY, _backZ;
  late final double _rightX, _rightZ;
  late final double _upX, _upY, _upZ;
  late final double _scale;

  /// The last projected point.
  double px = 0;
  double py = 0;

  /// Projects into [px] and [py], and returns pixels for one unit of length.
  double project(double x, double y, double z) {
    final dx = x - eyeX, dy = y - eyeY, dz = z - eyeZ;
    final depth = max(0.1, -(dx * _backX + dy * _backY + dz * _backZ));
    final unit = _scale / depth;
    px = _centerX + (dx * _rightX + dz * _rightZ) * unit;
    py = _centerY - (dx * _upX + dy * _upY + dz * _upZ) * unit;
    return unit;
  }

  /// The direction from the eye through a point on the screen.
  (double, double, double) rayThrough(Offset point) {
    final right = (point.dx - _centerX) / _scale;
    final up = (_centerY - point.dy) / _scale;
    return (
      _rightX * right + _upX * up - _backX,
      _upY * up - _backY,
      _rightZ * right + _upZ * up - _backZ,
    );
  }
}
