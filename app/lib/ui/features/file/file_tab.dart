import 'package:flutter/widgets.dart';

import '../../bench/run_controls/run_controls.dart';
import '../../bench/scenes/file_cursor.dart';
import '../../bench/strategy_times/strategy_times.dart';
import '../../bench/value_inspector/value_inspector.dart';
import '../../system/compositions/dial/dial.dart';
import '../../system/compositions/section/section.dart';
import '../../system/primitives/meter/meter.dart';
import '../shell/bench_model.dart';

/// Goes from the whole document down to the bytes of one value.
class FileTab extends StatelessWidget {
  const FileTab({super.key, required this.model});

  final BenchModel model;

  @override
  Widget build(BuildContext context) {
    final document = model.document;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Dial(
          label: 'Level of detail',
          stops: [for (final level in FileLevel.values) level.label],
          selected: model.cursor.level.index,
          onChanged: (place) => model.moveCursor(model.cursor.at(place)),
        ),
        if (document == null)
          Section(
            title: 'Making the file',
            note: model.failure ?? 'It is generated on this phone.',
            child: _times(),
          )
        else
          ValueInspector(
            document: document,
            cursor: model.cursor,
            child: _times(),
          ),
        RunControls(
          size: model.size,
          onSizeChanged: model.sizeChanged,
          fact: model.run == null ? 'Not measured' : 'Quick run',
        ),
      ],
    );
  }

  Widget _times() => StrategyTimes(
    size: MeterSize.thin,
    times: model.times,
    longest: model.longestTime,
    selected: model.strategy,
    onSelected: model.selectStrategy,
  );
}
