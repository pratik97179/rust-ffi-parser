import '../../../runs/document.dart';
import '../../../runs/experiments.dart';
import '../../bench/observation.dart';
import '../../bench/scenes/layer_scene.dart';
import '../../bench/wording.dart';
import 'bench_model.dart';

/// The title above the scene, and one sentence about it.
({String title, String text}) headingOf(BenchModel model, double frame) {
  final size = documentSizes[model.size].label;
  switch (model.tab) {
    case BenchTab.run:
      final run = model.run;
      return switch (model.phase) {
        RunPhase.measuring => (
          title: 'Measuring',
          text: 'The picture stands still, so that only decoding runs.',
        ),
        RunPhase.slowReplay => (
          title: 'One decode, slowed down',
          text: 'Blocks jump in while the app receives its objects.',
        ),
        RunPhase.fastReplay => (
          title: 'Decode ${model.shownReadings} of ${run!.readings.length}',
          text: 'Every wave is one decode that was measured.',
        ),
        RunPhase.idle when model.failure != null => (
          title: 'Something went wrong',
          text: model.failure!,
        ),
        RunPhase.idle when run != null => describeRun(run, frame),
        RunPhase.idle => (
          title: 'Three ways to decode',
          text: 'Choose a size, then start a run on this phone.',
        ),
      };
    case BenchTab.results:
      return (
        title: model.measurement.label,
        text: model.runs.isEmpty
            ? 'Nothing measured yet. Start a run first.'
            : '$size on this phone. Tap a bar or a row.',
      );
    case BenchTab.layers:
      final place = model.layer.round();
      return place == 0
          ? (
              title: 'One run, six layers',
              text: 'Turn the dial to lift them apart.',
            )
          : (
              title: RunLayer.values[place - 1].label,
              text: '$size on this phone.',
            );
    case BenchTab.file:
      final count = model.document?.length;
      return (
        title: 'Inside the file',
        text: count == null
            ? '$size.'
            : '$size, ${writeCount(count)} values. Tap a block to open it.',
      );
    case BenchTab.history:
      final experiment = experiments[model.experiment];
      return (
        title: experiment.question,
        text: '${experiment.id} is planned. It has no results yet.',
      );
  }
}
