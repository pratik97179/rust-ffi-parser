import 'package:flutter/widgets.dart';

import '../../../runs/document.dart';
import '../../../runs/quick_run.dart';
import '../../../runs/strategy.dart';
import '../../bench/frame_section/frame_section.dart';
import '../../bench/gap_verdict/gap_verdict.dart';
import '../../bench/heat_section/heat_section.dart';
import '../../bench/result_board/result_board.dart';
import '../../bench/size_curve/size_curve.dart';
import '../../bench/spread_section/spread_section.dart';
import '../../bench/stage_section/stage_section.dart';
import '../../bench/strategy_series.dart';
import '../../bench/wording.dart';
import '../../system/compositions/meter_rows/meter_rows.dart';
import '../../system/compositions/peek_sheet/peek_sheet.dart';
import '../../system/compositions/section/section.dart';
import '../shell/bench_model.dart';

/// All measurements of the chosen size, then a chart for each question.
class ResultsTab extends StatelessWidget {
  const ResultsTab({super.key, required this.model, required this.frame});

  final BenchModel model;
  final double frame;

  @override
  Widget build(BuildContext context) {
    final run = model.run;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetLead(
          child: ResultBoard(
            run: run,
            sizeLabel: documentSizes[model.size].label,
            frame: frame,
            selected: model.measurement,
            onSelected: model.selectMeasurement,
          ),
        ),
        SectionList(
          children: [
            SizeCurve(
              runs: model.runs,
              measurement: model.measurement,
              frame: frame,
              selected: model.size,
              onSelected: model.sizeChanged,
            ),
            if (run != null) ...[
              SpreadSection(run: run),
              StageSection(
                run: run,
                selected: model.stage,
                onSelected: model.selectStage,
              ),
              FrameSection(run: run, frame: frame),
              _throughput(run),
              SectionPair(
                first: HeatSection(run: run),
                second: GapVerdict(run: run),
              ),
            ],
            const Section(
              title: 'Not in quick runs',
              note:
                  'Memory, other phones and other document shapes need a fresh '
                  'app for each reading. The recorded experiments cover them.',
            ),
          ],
        ),
      ],
    );
  }

  Section _throughput(QuickRun run) {
    final values = Strategy.values.map(run.throughput).toList();
    final most = values.reduce((a, b) => a > b ? a : b);
    return Section(
      title: 'Throughput',
      aside: 'MB per second',
      child: MeterRows(
        rows: [
          for (final (index, strategy) in Strategy.values.indexed)
            (
              series: strategy.series,
              share: values[index] / most,
              value: writeNumber(values[index]),
              caption: null,
            ),
        ],
      ),
    );
  }
}
