import 'dart:math';

import 'package:flutter/widgets.dart';

import '../../../runs/quick_run.dart';
import '../../../runs/strategy.dart';
import '../../system/compositions/section/section.dart';
import '../../system/compositions/unit_grid/unit_grid.dart';
import '../strategy_series.dart';
import '../wording.dart';

/// The display frames that pass during one decode.
class FrameSection extends StatelessWidget {
  const FrameSection({super.key, required this.run, required this.frame});

  final QuickRun run;
  final double frame;

  static const _boxes = 20;

  @override
  Widget build(BuildContext context) {
    final longest = Strategy.values.map(run.total).reduce(max);
    final perBox = max(1, (longest / frame / _boxes).ceil());
    return Section(
      title: 'Missed frames',
      aside: perBox == 1
          ? '${writeMilliseconds(frame)} in each box'
          : '$perBox frames in each box',
      child: UnitGrid(
        boxes: _boxes,
        rows: [
          for (final strategy in Strategy.values)
            if (run.missedFrames(strategy, frame) case final missed)
              (
                series: strategy.series,
                missing: (missed / perBox).ceil(),
                value: writeCount(missed),
              ),
        ],
      ),
    );
  }
}
