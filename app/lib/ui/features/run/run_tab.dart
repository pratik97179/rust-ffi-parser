import 'dart:math';

import 'package:flutter/widgets.dart';

import '../../../runs/quick_run.dart';
import '../../../runs/strategy.dart';
import '../../bench/gap_verdict/gap_verdict.dart';
import '../../bench/heat_section/heat_section.dart';
import '../../bench/run_controls/run_controls.dart';
import '../../bench/run_log/run_log.dart';
import '../../bench/spread_section/spread_section.dart';
import '../../bench/strategy_times/strategy_times.dart';
import '../../bench/wording.dart';
import '../../system/compositions/peek_sheet/peek_sheet.dart';
import '../../system/compositions/section/section.dart';
import '../../system/primitives/action_button/action_button.dart';
import '../shell/bench_model.dart';

/// Starts a quick run and shows what it measures.
class RunTab extends StatelessWidget {
  const RunTab({super.key, required this.model, required this.onStart});

  final BenchModel model;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final run = model.run;
    final isDone = run != null && !model.isRunning;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetLead(
          child: Column(
            children: [
              RunControls(
                size: model.size,
                onSizeChanged: model.sizeChanged,
                fact: 'Quick run',
                action: model.isRunning
                    ? ActionButton(
                        model.isReplaying ? 'Skip' : 'Stop',
                        emphasis: ActionEmphasis.secondary,
                        onPressed: model.stopRun,
                      )
                    : ActionButton(
                        'Start run',
                        onPressed: model.document == null ? null : onStart,
                      ),
              ),
              StrategyTimes(
                times: model.times,
                longest: model.longestTime,
                selected: model.strategy,
                onSelected: model.selectStrategy,
              ),
              _log(run),
            ],
          ),
        ),
        if (isDone)
          SectionList(
            children: [
              SpreadSection(run: run),
              SectionPair(
                first: HeatSection(run: run),
                second: GapVerdict(run: run),
              ),
            ],
          ),
      ],
    );
  }

  Widget _log(QuickRun? run) {
    if (run == null) {
      return const Section(
        title: 'What a run does',
        note:
            'Each strategy decodes this file up to 30 times. The picture stands '
            'still for a few seconds. Then the measured times are played back.',
      );
    }
    if (model.phase == RunPhase.slowReplay) return _stageLog(run);
    final shown = min(model.shownReadings, run.readings.length);
    return RunLog(
      title: model.isRunning ? 'Replay' : 'Last run',
      aside: model.isRunning
          ? '$shown of ${run.readings.length} decodes'
          : '${run.readings.length} decodes',
      lines: [
        for (var i = max(0, shown - RunLog.length); i < shown; i++)
          (
            number: i + 1,
            strategy: run.readings[i].strategy,
            text: run.readings[i].strategy.label,
            value: writeMilliseconds(run.readings[i].total),
          ),
      ],
    );
  }

  /// The stages that the slow replay has passed.
  RunLog _stageLog(QuickRun run) {
    final events = <({double at, Strategy strategy, String text})>[];
    for (final strategy in Strategy.values) {
      final now = model.progressOf(strategy)!.time;
      var start = 0.0;
      for (final stage in run.stages(strategy)) {
        if (start <= now) {
          events.add((at: start, strategy: strategy, text: stage.stage.label));
        }
        start += stage.time;
      }
      if (now >= run.stageTotal(strategy)) {
        events.add((at: now, strategy: strategy, text: 'Ready to use'));
      }
    }
    events.sort((a, b) => a.at.compareTo(b.at));
    final first = max(0, events.length - RunLog.length);
    return RunLog(
      title: 'Replay',
      aside: 'One decode, slowed down',
      lines: [
        for (final (index, event) in events.indexed.skip(first))
          (
            number: index + 1,
            strategy: event.strategy,
            text: event.text,
            value: writeMilliseconds(event.at),
          ),
      ],
    );
  }
}
