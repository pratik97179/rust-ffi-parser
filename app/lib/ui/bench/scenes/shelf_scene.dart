import '../../../runs/experiments.dart';
import '../../../runs/strategy.dart';
import '../../system/foundations/scene/scene_box.dart';
import '../../system/foundations/tokens/tokens.dart';
import 'blocks.dart';

/// One plate for each experiment. Its bars stay flat until it has results.
abstract final class ShelfScene {
  static const _columns = 4;
  static const _lift = 0.5;

  static double _xOf(int index) => Station.shelf - 2.7 + index % _columns * 1.8;
  static double _zOf(int index) => index ~/ _columns * 3.1 - 1.5;

  static List<SceneBox> boxes(int selected) {
    final boxes = <SceneBox>[];
    for (var i = 0; i < experiments.length; i++) {
      final height = 0.24 + (i == selected ? _lift : 0);
      final plate = boxes.length;
      boxes.add(
        SceneBox(
          x: _xOf(i),
          y: 0,
          z: _zOf(i),
          width: 1.6,
          height: height,
          depth: 2.7,
          color: i == selected ? Tone.accent.color : Tone.sheet.color,
          tag: i,
        ),
      );
      for (final strategy in Strategy.values) {
        boxes.add(
          SceneBox(
            x: _xOf(i) + (strategy.index - 1) * 0.45,
            y: height,
            z: _zOf(i),
            width: 0.36,
            height: 0.08,
            depth: 1.5,
            color: emptyColor,
            tier: 1,
            on: plate,
            tag: i,
          ),
        );
      }
    }
    return boxes;
  }

  static List<SceneTag> tags(int selected) => [
    for (final (index, experiment) in experiments.indexed)
      SceneTag(
        x: _xOf(index),
        y: index == selected ? 1.4 : 0.7,
        z: _zOf(index),
        text: experiment.id,
        look: index == selected ? SceneTagLook.chip : SceneTagLook.plain,
      ),
  ];
}
