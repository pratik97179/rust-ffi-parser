import 'dart:convert';

import 'random.dart';
import 'schema.dart';

/// One group of launches that is compared within an experiment.
class Arm {
  Arm._(Map<String, dynamic> json)
    : name = json['name'] as String,
      strategy = json['strategy'] as String,
      logSteps = json['logSteps'] as bool? ?? true;

  final String name;
  final String strategy;
  final bool logSteps;
}

/// Every combination of a dataset and an arm, measured in one way.
class Pass {
  Pass._(Map<String, dynamic> json)
    : mode = Mode.values.byName(json['mode'] as String),
      repeats = json['repeats'] as int,
      datasets = (json['datasets'] as List<dynamic>).cast<String>(),
      arms = [
        for (final arm in json['arms'] as List<dynamic>)
          Arm._(arm as Map<String, dynamic>),
      ];

  final Mode mode;
  final int repeats;
  final List<String> datasets;

  /// The first arm is the one that the others are compared with.
  final List<Arm> arms;
}

typedef Cell = ({Mode mode, String dataset, Arm arm});

class Experiment {
  Experiment(this.json)
    : id = json['id'] as String,
      seed = json['seed'] as int,
      rest = Duration(milliseconds: json['restMs'] as int),
      passes = [
        for (final pass in json['passes'] as List<dynamic>)
          Pass._(pass as Map<String, dynamic>),
      ];

  factory Experiment.parse(String source) =>
      Experiment(jsonDecode(source) as Map<String, dynamic>);

  final Map<String, dynamic> json;
  final String id;
  final int seed;

  /// Pause between two launches, so the phone can cool down.
  final Duration rest;

  final List<Pass> passes;

  Set<String> get datasets => {for (final pass in passes) ...pass.datasets};

  /// Rounds of launches in random order. A round holds every cell once, which
  /// spreads slow changes of the phone evenly over all cells.
  ///
  /// Cells that need the build with [countsAllocations] are listed separately.
  List<List<Cell>> rounds({required bool countsAllocations}) {
    final random = SplitMix64(countsAllocations ? ~seed : seed);
    final chosen = [
      for (final pass in passes)
        if ((pass.mode == Mode.native) == countsAllocations) pass,
    ];
    final count = chosen.fold(0, (most, pass) {
      return pass.repeats > most ? pass.repeats : most;
    });
    return [
      for (var round = 0; round < count; round++)
        _shuffled([
          for (final pass in chosen)
            if (round < pass.repeats)
              for (final dataset in pass.datasets)
                for (final arm in pass.arms)
                  (mode: pass.mode, dataset: dataset, arm: arm),
        ], random),
    ];
  }

  static List<Cell> _shuffled(List<Cell> cells, SplitMix64 random) {
    for (var i = cells.length - 1; i > 0; i--) {
      final j = random.below(i + 1);
      final cell = cells[i];
      cells[i] = cells[j];
      cells[j] = cell;
    }
    return cells;
  }
}
