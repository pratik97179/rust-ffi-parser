import '../../../runs/strategy.dart';
import '../../bench/scenes/tray_scene.dart';
import '../../system/foundations/scene/scene_controller.dart';

/// A soft jump that runs over one tray, from the back to the front.
class TrayWave {
  TrayWave(this._strategy);

  static const _seconds = 0.5;
  static const _steps = 18;

  final Strategy _strategy;
  double _time = 0;
  int _done = -1;

  bool get isOver => _time > 1.05;

  void advance(double seconds, SceneController scene) {
    _time += seconds / _seconds;
    final now = (_time * _steps).floor().clamp(0, _steps - 1);
    for (var step = _done + 1; step <= now; step++) {
      for (var column = 0; column < TrayScene.columns; column++) {
        // The middle of the wave is a little ahead.
        final row = (step - (column - 2.5).abs() * 0.5).floor();
        if (row < 0 || row >= TrayScene.rows) continue;
        scene.jump(
          'trays',
          TrayScene.indexOf(_strategy, row * TrayScene.columns + column),
          11.0 + (column * 7 + row * 3) % 5,
        );
      }
    }
    _done = now;
  }
}
