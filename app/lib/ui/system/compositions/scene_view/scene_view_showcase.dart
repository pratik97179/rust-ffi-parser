import 'package:flutter/widgets.dart';

import '../../foundations/scene/scene_box.dart';
import '../../foundations/scene/scene_camera.dart';
import '../../foundations/scene/scene_controller.dart';
import '../../foundations/tokens/tokens.dart';
import '../../showcase/showcase.dart';
import 'scene_view.dart';

const sceneViewShowcase = Showcase(
  name: 'SceneView',
  purpose: 'Shows a 3D scene. Drag to turn it, tap a block to make it jump.',
  tokens: ['color.room', 'text.tag', 'text.glyph', 'round.tag'],
  examples: {'Three blocks on a plate': _Example()},
);

class _Example extends StatefulWidget {
  const _Example();

  @override
  State<_Example> createState() => _ExampleState();
}

class _ExampleState extends State<_Example> {
  static const _height = 260.0;

  final _scene = SceneController()
    ..look(const CameraPose(yaw: 0.5, pitch: 0.7))
    ..put('blocks', [
      SceneBox(
        x: 0,
        y: 0,
        z: 0,
        width: 8,
        height: 0.3,
        depth: 4,
        color: Tone.sheet.color,
      ),
      for (final (index, tone) in const [
        Tone.seriesFirst,
        Tone.seriesSecond,
        Tone.seriesThird,
      ].indexed)
        SceneBox(
          x: (index - 1) * 2.4,
          y: 0.3,
          z: 0,
          width: 1.6,
          height: index + 1,
          depth: 1.6,
          color: tone.color,
          tier: 1,
          on: 0,
          tag: index + 1,
        ),
    ])
    ..tags = const [
      SceneTag(x: 0, y: 2.8, z: 0, text: 'Chip', look: SceneTagLook.chip),
      SceneTag(x: 0, y: 0, z: 2.6, text: 'Large', look: SceneTagLook.large),
    ];

  @override
  void dispose() {
    _scene.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: _height,
    child: LayoutBuilder(
      builder: (context, constraints) {
        _scene.fitInto(Offset.zero & constraints.biggest);
        return SceneView(
          controller: _scene,
          description: 'Three blocks on a plate',
          onPicked: (index) => _scene.jump('blocks', index as int, 9),
        );
      },
    ),
  );
}
