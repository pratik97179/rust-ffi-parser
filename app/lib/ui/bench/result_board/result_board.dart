import 'package:flutter/widgets.dart';

import '../../../runs/quick_run.dart';
import '../../../runs/strategy.dart';
import '../../system/compositions/series.dart';
import '../../system/compositions/value_table/value_table.dart';
import '../measurement.dart';
import '../strategy_series.dart';

/// Every measurement of every strategy for one document size. A value stands
/// out when it leads by at least a tenth.
class ResultBoard extends StatelessWidget {
  const ResultBoard({
    super.key,
    required this.run,
    required this.sizeLabel,
    required this.frame,
    required this.selected,
    required this.onSelected,
  });

  final QuickRun? run;
  final String sizeLabel;
  final double frame;
  final Measurement selected;
  final ValueChanged<Measurement> onSelected;

  @override
  Widget build(BuildContext context) {
    final run = this.run;
    return ValueTable(
      corner: sizeLabel,
      columns: [
        for (final strategy in Strategy.values)
          Series(
            letter: strategy.letter,
            name: strategy.label.replaceFirst('Plain ', ''),
            tone: strategy.tone,
          ),
      ],
      rows: [
        for (final measurement in Measurement.values)
          (
            name: measurement.label,
            values: [
              for (final strategy in Strategy.values)
                measurement.write(
                  run == null
                      ? null
                      : measurement.of(run, strategy, frame: frame),
                ),
            ],
            best: run == null
                ? null
                : measurement.leader(run, frame: frame)?.index,
          ),
      ],
      selected: selected.index,
      onSelected: (index) => onSelected(Measurement.values[index]),
    );
  }
}
