import '../../../runs/strategy.dart';
import '../../bench/scenes/blocks.dart';
import '../../bench/scenes/field_scene.dart';
import '../../bench/scenes/file_cursor.dart';
import '../../bench/scenes/file_scene.dart';
import '../../bench/scenes/layer_scene.dart';
import '../../bench/scenes/shelf_scene.dart';
import '../../bench/scenes/tray_scene.dart';
import '../../system/foundations/scene/scene_box.dart';
import '../../system/foundations/scene/scene_camera.dart';
import '../../system/foundations/scene/scene_controller.dart';
import 'bench_model.dart';
import 'tray_wave.dart';

/// Keeps the scene in step with the model. The scenes of all tabs stand in one
/// room, and the camera walks between them.
class Room {
  Room(this._model);

  final BenchModel _model;

  /// Hides the scenes of other tabs, which a turned camera could see.
  final scene = SceneController(reach: 12);

  /// The length of one display frame in milliseconds.
  double frame = 1000 / 60;

  BenchTab? _shownTab;
  RunLayer? _shownLayer;
  FileLevel _shownLevel = FileLevel.file;
  final _filled = {for (final strategy in Strategy.values) strategy: 0.0};
  final _waves = <TrayWave>[];

  void dispose() => scene.dispose();

  /// What each group was last laid out from.
  final _sources = <String, Object?>{};

  /// Lays out a group again, unless it would look the same. [source] holds
  /// everything that the boxes depend on.
  void _put(
    String name,
    Object source,
    List<SceneBox> Function() boxes, {
    SceneOrigin Function(SceneBox box)? from,
    double Function(int index)? wait,
  }) {
    if (_sources[name] == source) return;
    _sources[name] = source;
    scene.put(name, boxes(), from: from, wait: wait);
  }

  /// Lays out the scene of the present tab again.
  void sync() {
    final tab = _model.tab;
    final isNewTab = tab != _shownTab;
    if (isNewTab) {
      scene.look(_poseOf(tab), jump: _shownTab == null);
      _shownTab = tab;
      _shownLayer = null;
    }
    switch (tab) {
      case BenchTab.run:
        _syncTrays();
      case BenchTab.results:
        final field = FieldScene(
          runs: _model.runs,
          measurement: _model.measurement,
          size: _model.size,
          frame: frame,
        );
        scene
          ..put('field', field.boxes())
          ..tags = field.tags();
      case BenchTab.layers:
        _syncLayers(isNewTab: isNewTab);
      case BenchTab.file:
        _syncFile(isNewTab: isNewTab);
      case BenchTab.history:
        scene
          ..put('shelf', ShelfScene.boxes(_model.experiment))
          ..tags = ShelfScene.tags(_model.experiment);
    }
  }

  static CameraPose _poseOf(BenchTab tab) => switch (tab) {
    BenchTab.run => const CameraPose(
      y: 0.4,
      z: 0.1,
      yaw: 0.34,
      pitch: 0.88,
      distance: 41,
    ),
    BenchTab.results => const CameraPose(
      x: Station.field,
      y: 1.3,
      yaw: 0.56,
      pitch: 0.6,
      distance: 42,
    ),
    BenchTab.layers => const CameraPose(
      x: Station.layers,
      y: 2.4,
      yaw: 0.7,
      pitch: 0.5,
      distance: 43,
    ),
    BenchTab.file => const CameraPose(
      x: Station.file,
      y: 0.4,
      yaw: 0.3,
      pitch: 1,
      distance: 40,
    ),
    BenchTab.history => const CameraPose(
      x: Station.shelf,
      y: 0.7,
      yaw: 0.36,
      pitch: 0.74,
      distance: 38,
    ),
  };

  void _syncTrays() {
    final hasRun = _model.run != null;
    final filled = {
      for (final strategy in Strategy.values)
        strategy: _model.progressOf(strategy)?.filled ?? 0.0,
    };
    // Only whole blocks count, so most frames leave the trays as they are.
    final steps = [
      for (final share in filled.values) (share * TrayScene.blocks).ceil(),
    ];
    _put('trays', (
      _model.document,
      hasRun,
      steps[0],
      steps[1],
      steps[2],
    ), () => TrayScene.boxes(_model.document, hasRun ? filled : null));
    scene.tags = TrayScene.tags();
    for (final strategy in Strategy.values) {
      final before = (_filled[strategy]! * TrayScene.blocks).ceil();
      final after = filled[strategy]! * TrayScene.blocks;
      if (_model.phase == RunPhase.slowReplay) {
        for (var i = before; i < after; i++) {
          scene.jump('trays', TrayScene.indexOf(strategy, i), 9);
        }
      }
      _filled[strategy] = filled[strategy]!;
    }
  }

  void _syncLayers({required bool isNewTab}) {
    final layers = LayerScene(
      document: _model.document,
      runs: _model.runs,
      size: _model.size,
      strategy: _model.strategy,
      frame: frame,
      place: _model.layer,
    );
    for (final MapEntry(:key, :value) in layers.boxes().entries) {
      scene.put('layer ${key.label}', value);
    }
    final selected = layers.selected;
    final height = selected == null ? 2.4 : selected.index * layers.gap + 0.5;
    var pose = scene.target.copyWith(
      y: height,
      distance: selected == null ? 43 : 37,
    );
    // The angle only changes with the layer, so a turned view stays turned.
    if (isNewTab || selected != _shownLayer) {
      pose = pose.copyWith(
        yaw: selected == null ? 0.7 : 0.46,
        pitch: selected == null ? 0.5 : 0.86,
      );
    }
    _shownLayer = selected;
    scene
      ..tags = const []
      ..look(pose);
  }

  void _syncFile({required bool isNewTab}) {
    final document = _model.document;
    if (document == null) {
      _put('file', 'none', () => const []);
      scene.tags = const [];
      return;
    }
    final cursor = _model.cursor;
    final file = FileScene(document, cursor, _model.strategy);
    final before = _shownLevel;
    final isNewLevel = cursor.level != before;
    _shownLevel = cursor.level;
    final source = (
      document,
      cursor.level,
      cursor.part,
      cursor.block,
      cursor.value,
      _model.strategy,
    );
    if (_sources['file'] != source) scene.tags = file.tags();
    _put(
      'file',
      source,
      file.boxes,
      from: isNewLevel ? file.originFrom(before) : null,
      wait: isNewLevel
          ? (index) => (index * 0.0006).clamp(0, 0.16).toDouble()
          : null,
    );
    if (isNewTab) scene.tags = file.tags();
    scene.look(
      scene.target.copyWith(
        x: file.view.x,
        z: file.view.z,
        distance: file.view.distance,
      ),
    );
  }

  /// Moves the replay on. Returns whether it needs another frame.
  bool onFrame(double seconds) {
    if (_model.tab != BenchTab.run) {
      if (_model.isReplaying) _model.advance(seconds);
      return _model.isReplaying;
    }
    for (final reading in _model.advance(seconds)) {
      _waves.add(TrayWave(reading.strategy));
    }
    for (final wave in _waves) {
      wave.advance(seconds, scene);
    }
    _waves.removeWhere((wave) => wave.isOver);
    return _model.isReplaying || _waves.isNotEmpty;
  }

  void pick(Object tag) {
    switch (tag) {
      case final Strategy strategy:
        _model.selectStrategy(strategy);
        if (!_model.isRunning && _model.run != null) {
          _waves.add(TrayWave(strategy));
        }
      case (:final int size, :final Strategy strategy):
        _model
          ..selectSize(size)
          ..selectStrategy(strategy);
      case final RunLayer layer:
        final place = layer.index + 1;
        _model.turnLayers(_model.layer.round() == place ? 0 : place.toDouble());
      case final FileTarget target:
        final cursor = _model.cursor;
        _model.moveCursor(switch (target) {
          PartTarget(:final part) => FileCursor(place: 1, part: part),
          BlockTarget(:final block) => FileCursor(
            place: 2,
            part: cursor.part,
            block: block,
          ),
          ValueTarget(:final value) => FileCursor(
            place: 3,
            part: cursor.part,
            block: cursor.block,
            value: value,
          ),
        });
      case final int experiment:
        _model.selectExperiment(experiment);
    }
  }
}
