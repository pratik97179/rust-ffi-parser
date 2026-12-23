import 'package:flutter/widgets.dart';

import '../../../runs/quick_run.dart';
import '../../../runs/strategy.dart';
import '../../system/compositions/dot_strip/dot_strip.dart';
import '../../system/compositions/section/section.dart';
import '../strategy_series.dart';
import '../wording.dart';

/// Every decode of a run as a dot.
class SpreadSection extends StatelessWidget {
  const SpreadSection({super.key, required this.run});

  final QuickRun run;

  @override
  Widget build(BuildContext context) => Section(
    title: 'Spread of decodes',
    aside: '${run.rounds} each, band is the 95% interval',
    child: DotStrip(
      write: writeMilliseconds,
      rows: [
        for (final strategy in Strategy.values)
          if (QuickRun.middleOf(run.totals(strategy)) case final middle)
            (
              series: strategy.series,
              values: run.totals(strategy),
              median: middle.median,
              low: middle.low,
              high: middle.high,
            ),
      ],
    ),
  );
}
