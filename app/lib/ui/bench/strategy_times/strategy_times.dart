import 'dart:math';

import 'package:flutter/widgets.dart';

import '../../../runs/strategy.dart';
import '../../system/compositions/meter_rows/meter_rows.dart';
import '../../system/primitives/meter/meter.dart';
import '../strategy_series.dart';
import '../wording.dart';

/// A time in milliseconds, and what the strategy is doing at that time.
typedef StrategyTime = ({double time, String caption});

/// The time of each strategy as a bar. Tap one to choose that strategy.
class StrategyTimes extends StatelessWidget {
  const StrategyTimes({
    super.key,
    required this.times,
    required this.longest,
    required this.selected,
    required this.onSelected,
    this.size = MeterSize.regular,
  });

  /// Empty before a run.
  final Map<Strategy, StrategyTime> times;

  /// The time that fills a whole bar.
  final double longest;

  final Strategy selected;
  final ValueChanged<Strategy> onSelected;
  final MeterSize size;

  @override
  Widget build(BuildContext context) => MeterRows(
    size: size,
    selected: selected.index,
    onSelected: (index) => onSelected(Strategy.values[index]),
    rows: [
      for (final strategy in Strategy.values)
        if (times[strategy] case final time)
          (
            series: strategy.series,
            share: time == null ? 0 : time.time / max(longest, 1e-9),
            value: time == null ? noValue : writeMilliseconds(time.time),
            caption: time?.caption ?? 'Not measured',
          ),
    ],
  );
}
