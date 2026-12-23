import 'package:flutter/widgets.dart';

import '../../../runs/experiments.dart';
import '../../system/compositions/choice_list/choice_list.dart';
import '../shell/bench_model.dart';

/// The experiments of the project, in order.
class HistoryTab extends StatelessWidget {
  const HistoryTab({super.key, required this.model});

  final BenchModel model;

  @override
  Widget build(BuildContext context) => ChoiceList(
    choices: [
      for (final experiment in experiments)
        (lead: experiment.id, text: experiment.question, aside: 'Planned'),
    ],
    selected: model.experiment,
    onSelected: model.selectExperiment,
  );
}
