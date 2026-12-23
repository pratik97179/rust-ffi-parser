import '../../../runs/document.dart';
import '../../../runs/strategy.dart';
import '../../system/foundations/scene/scene_box.dart';
import '../../system/foundations/tokens/tokens.dart';
import '../strategy_series.dart';
import 'blocks.dart';

/// Three trays with blocks for values of the document. They fill up as each
/// strategy delivers its objects.
abstract final class TrayScene {
  static const columns = 6;
  static const rows = 16;
  static const blocks = columns * rows;
  static const _pitch = 3.1;

  /// [filled] is the share of each tray that is ready, or null before a run.
  static List<SceneBox> boxes(
    Document? document,
    Map<Strategy, double>? filled,
  ) {
    final boxes = <SceneBox>[];
    for (final strategy in Strategy.values) {
      final x = (strategy.index - 1) * _pitch;
      final slab = boxes.length;
      boxes.add(
        SceneBox(
          x: x,
          y: 0,
          z: 0,
          width: 2.8,
          height: 0.3,
          depth: 7.4,
          color: Tone.sheet.color,
          tag: strategy,
        ),
      );
      for (var i = 0; i < blocks; i++) {
        final share = i / blocks;
        final value = document?[(share * document.length).floor()];
        final isReady = value != null && share < (filled?[strategy] ?? 0);
        boxes.add(
          SceneBox(
            x: x - 1.03 + i % columns * 0.412,
            y: 0.3,
            z: -3.18 + i ~/ columns * 0.424,
            width: 0.36,
            height: isReady ? valueHeight(value, rate: 0.05) : 0.05,
            depth: 0.37,
            color: isReady
                ? valueColor(strategy.tone.color, value.kind)
                : emptyColor,
            tier: 1,
            on: slab,
            tag: strategy,
          ),
        );
      }
    }
    return boxes;
  }

  /// Where block [index] of a strategy is in [boxes].
  static int indexOf(Strategy strategy, int index) =>
      strategy.index * (blocks + 1) + 1 + index;

  static List<SceneTag> tags() => [
    for (final strategy in Strategy.values)
      SceneTag(
        x: (strategy.index - 1) * _pitch,
        y: 0.4,
        z: 4.35,
        text: strategy.label,
        look: SceneTagLook.large,
      ),
  ];
}
