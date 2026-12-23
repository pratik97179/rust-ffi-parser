import 'dart:math';

import 'package:flutter/widgets.dart';

import '../../../runs/quick_run.dart';
import '../../../runs/strategy.dart';
import '../../system/compositions/section/section.dart';
import '../../system/compositions/stacked_bars/stacked_bars.dart';
import '../strategy_series.dart';
import '../wording.dart';

/// One stage of one strategy, by its place in the order of stages.
typedef SelectedStage = ({Strategy strategy, int index});

/// What each strategy spends its time on.
class StageSection extends StatelessWidget {
  const StageSection({
    super.key,
    required this.run,
    required this.selected,
    required this.onSelected,
  });

  final QuickRun run;
  final SelectedStage selected;
  final ValueChanged<SelectedStage> onSelected;

  @override
  Widget build(BuildContext context) {
    final (:strategy, :index) = selected;
    final stage = run.stages(strategy)[index];
    final share = stage.time / run.stageTotal(strategy) * 100;
    final longest = Strategy.values.map(run.stageTotal).reduce(max);
    return Section(
      title: 'Where the time goes',
      aside:
          '${stage.stage.label}, ${writeMilliseconds(stage.time)}, '
          '${share.round()}%',
      note: 'Pale parts leave the screen free. Tap one to name it.',
      child: StackedBars(
        bars: [
          for (final strategy in Strategy.values)
            (
              series: strategy.series,
              parts: [
                for (final stage in run.stages(strategy))
                  (
                    name: stage.stage.label,
                    share: stage.time / longest,
                    isQuiet: !stage.isBusy,
                  ),
              ],
            ),
        ],
        selected: (bar: strategy.index, part: index),
        onSelected: (bar, part) =>
            onSelected((strategy: Strategy.values[bar], index: part)),
      ),
    );
  }
}
