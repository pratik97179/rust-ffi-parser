import 'dart:math';
import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'scene_box.dart';
import 'scene_camera.dart';
import 'scene_group.dart';

/// Where a box appears from when a layout replaces another one.
typedef SceneOrigin = ({double x, double y, double z, double scale});

/// Moves the boxes and the camera of one scene with springs.
class SceneController extends ChangeNotifier {
  SceneController({this.reach = double.infinity});

  /// Boxes further than this to the left or right of the camera's target are
  /// not drawn.
  final double reach;

  // Tuned by eye together: softer jumps look heavy, stiffer moves look abrupt.
  static const _stiffness = 190.0;
  static const _damping = 25.5;
  static const _jumpDamping = 11.0;
  static const _bounce = 0.32;
  static const _colorRate = 9.0;
  static const _cameraStiffness = 95.0;
  static const _cameraDamping = 19.0;
  static const _longestStep = 0.033;

  /// Shows every change at once.
  bool calm = false;

  final _groups = <String, SceneGroup>{};
  final _camera = const CameraPose().toList();
  final _cameraSpeed = List.filled(6, 0.0);
  final _frame = List.filled(4, 0.0);
  final _frameSpeed = List.filled(4, 0.0);
  Rect? _frameTarget;
  var _target = const CameraPose();
  var _tags = const <SceneTag>[];
  bool _held = false;
  bool _moving = false;

  Iterable<SceneGroup> get groups => _groups.values;
  CameraPose get camera => CameraPose.fromList(_camera);
  CameraPose get target => _target;
  List<SceneTag> get tags => _tags;

  /// The part of the view that the scene has to fit into.
  Rect get frame => Rect.fromLTRB(_frame[0], _frame[1], _frame[2], _frame[3]);
  bool get isMoving => _moving;

  set tags(List<SceneTag> value) {
    _tags = value;
    _wake();
  }

  /// Fits the scene into another part of the view. It glides there, except for
  /// the first time and with [jump].
  void fitInto(Rect frame, {bool jump = false}) {
    if (frame == _frameTarget) return;
    if (jump || calm || _frameTarget == null) {
      _frame.setAll(0, _edgesOf(frame));
      _frameSpeed.fillRange(0, 4, 0);
    }
    _frameTarget = frame;
    _wake();
  }

  static List<double> _edgesOf(Rect rect) => [
    rect.left,
    rect.top,
    rect.right,
    rect.bottom,
  ];

  /// Moves the camera, or places it there when [jump] is set.
  void look(CameraPose pose, {bool jump = false}) {
    _target = pose;
    if (jump || calm) {
      _camera.setAll(0, pose.toList());
      _cameraSpeed.fillRange(0, _cameraSpeed.length, 0);
    }
    _wake();
  }

  /// Turns the camera with a finger. It follows without a spring.
  void turn(double yaw, double pitch) {
    _held = true;
    _camera[3] += yaw;
    _camera[4] = (_camera[4] + pitch).clamp(0.12, 1.4);
    _target = _target.copyWith(yaw: _camera[3], pitch: _camera[4]);
    _wake();
  }

  /// Lets go of the camera, which keeps [speed] in radians a second.
  void release(double speed) {
    _held = false;
    if (!calm) {
      _cameraSpeed[3] = speed;
      _target = _target.copyWith(yaw: _camera[3] + speed * 0.07);
    }
    _wake();
  }

  /// Gives [name] a new layout. Boxes go there with springs, or start from
  /// [from] when a finer or coarser layout replaces the present one.
  void put(
    String name,
    List<SceneBox> boxes, {
    SceneOrigin Function(SceneBox box)? from,
    double Function(int index)? wait,
  }) {
    const stride = SceneGroup.stride;
    final group = _groups.putIfAbsent(name, SceneGroup.new)..grow(boxes.length);
    final before = group.boxes.length;
    final goal = group.goal, now = group.now, speed = group.speed;
    for (var i = 0; i < max(boxes.length, group.length); i++) {
      final o = i * stride;
      if (i >= boxes.length) {
        goal.fillRange(o + 3, o + 6, 0);
        group.wait[i] = 0;
        continue;
      }
      final box = boxes[i];
      goal
        ..[o] = box.x
        ..[o + 1] = box.y + box.height / 2
        ..[o + 2] = box.z
        ..[o + 3] = box.width
        ..[o + 4] = box.height
        ..[o + 5] = box.depth
        ..[o + 6] = box.color.r
        ..[o + 7] = box.color.g
        ..[o + 8] = box.color.b
        ..[o + 9] = box.opacity;
      final fresh = i >= before || (now[o + 3] == 0 && now[o + 5] == 0);
      if (calm || fresh || from != null) {
        now.setRange(o, o + stride, goal, o);
        speed.fillRange(o, o + stride, 0);
        if (!calm && from != null) {
          final origin = from(box);
          now
            ..[o] = origin.x
            ..[o + 1] = origin.y
            ..[o + 2] = origin.z;
          for (var j = 3; j < 6; j++) {
            now[o + j] = goal[o + j] * origin.scale;
          }
        } else if (!calm) {
          now
            ..[o + 1] = box.y
            ..[o + 4] = 0;
        }
      }
      group.wait[i] = calm || wait == null ? 0 : wait(i);
    }
    group
      ..length = max(boxes.length, group.length)
      ..boxes = boxes;
    if (calm) group.length = boxes.length;
    _wake();
  }

  /// Makes one box jump up softly, bounce once and settle.
  void jump(String name, int index, double speed) {
    final group = _groups[name];
    if (calm || group == null || index >= group.boxes.length) return;
    final o = index * SceneGroup.stride + 1;
    group.jumping[index] = 1;
    group.speed[o] = max(group.speed[o], speed);
    _wake();
  }

  /// Moves everything by [seconds]. Returns whether anything still moves.
  bool step(double seconds) {
    final dt = min(seconds, _longestStep);
    var moving = _stepCamera(dt);
    for (final group in _groups.values) {
      if (_stepGroup(group, dt)) {
        moving = true;
      } else {
        group.length = group.boxes.length;
      }
    }
    _moving = moving;
    notifyListeners();
    return moving;
  }

  bool _stepGroup(SceneGroup group, double dt) {
    const stride = SceneGroup.stride;
    final now = group.now, goal = group.goal, speed = group.speed;
    var moving = false;
    for (var i = 0; i < group.length; i++) {
      if (group.wait[i] > 0) {
        group.wait[i] -= dt;
        moving = true;
        continue;
      }
      for (var j = 0; j < stride; j++) {
        final q = i * stride + j;
        final gap = goal[q] - now[q];
        if (gap == 0 && speed[q] == 0) continue;
        if (j > 5) {
          if (gap.abs() < 0.002) {
            now[q] = goal[q];
          } else {
            now[q] += gap * min(1, dt * _colorRate);
            moving = true;
          }
          continue;
        }
        final jumping = j == 1 && group.jumping[i] == 1;
        final damping = jumping ? _jumpDamping : _damping;
        speed[q] += (gap * _stiffness - speed[q] * damping) * dt;
        now[q] += speed[q] * dt;
        // Only a box at nearly full height can land. A growing one is lifted.
        final landed =
            now[q] < goal[q] && speed[q] < 0 && now[q + 3] > goal[q + 3] * 0.8;
        if (jumping && landed) {
          now[q] = goal[q];
          speed[q] *= -_bounce;
          if (speed[q] < 0.9) {
            speed[q] = 0;
            group.jumping[i] = 0;
          }
        }
        if (gap.abs() < 0.0008 && speed[q].abs() < 0.004) {
          now[q] = goal[q];
          speed[q] = 0;
        } else {
          moving = true;
        }
      }
    }
    return moving;
  }

  bool _stepCamera(double dt) {
    var moving = false;
    final goal = _target.toList();
    for (var i = 0; i < goal.length; i++) {
      if (_held && (i == 3 || i == 4)) {
        _cameraSpeed[i] = 0;
        continue;
      }
      if (_glide(_camera, _cameraSpeed, i, goal[i], dt, 0.0006)) moving = true;
    }
    if (_frameTarget case final frame?) {
      for (final (i, edge) in _edgesOf(frame).indexed) {
        if (_glide(_frame, _frameSpeed, i, edge, dt, 0.1)) moving = true;
      }
    }
    return moving;
  }

  /// Moves one value towards [goal]. It rests when it is closer than [near].
  bool _glide(
    List<double> now,
    List<double> speed,
    int i,
    double goal,
    double dt,
    double near,
  ) {
    final gap = goal - now[i];
    speed[i] += (gap * _cameraStiffness - speed[i] * _cameraDamping) * dt;
    now[i] += speed[i] * dt;
    if (calm || (gap.abs() < near && speed[i].abs() < near * 7)) {
      now[i] = goal;
      speed[i] = 0;
      return false;
    }
    return true;
  }

  void _wake() {
    _moving = true;
    notifyListeners();
  }
}
