import '../strategies/stages.dart';

/// The three ways to decode that the app compares.
enum Strategy {
  dart(
    'Plain Dart',
    letter: 'D',
    delivery: Stage.json,
    mainStages: {Stage.utf8, Stage.json},
  ),
  worker(
    'Worker',
    letter: 'W',
    delivery: Stage.receive,
    mainStages: {Stage.send, Stage.receive},
  ),
  rust(
    'Rust',
    letter: 'R',
    delivery: Stage.build,
    mainStages: {
      Stage.copyIn,
      Stage.parse,
      Stage.encode,
      Stage.dropTree,
      Stage.build,
      Stage.free,
    },
  );

  const Strategy(
    this.label, {
    required this.letter,
    required this.delivery,
    required this.mainStages,
  });

  final String label;
  final String letter;

  /// The stage in which the main isolate gets its objects.
  final Stage delivery;

  /// The stages during which the main isolate can do nothing else.
  final Set<Stage> mainStages;
}
