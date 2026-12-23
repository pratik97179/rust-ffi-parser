import '../../runs/quick_run.dart';
import '../../runs/strategy.dart';
import 'wording.dart';

/// Says what one quick run showed, without giving advice.
({String title, String text}) describeRun(QuickRun run, double frame) {
  final order = [...Strategy.values]
    ..sort((a, b) => run.total(a).compareTo(run.total(b)));
  final lead = 1 - run.total(order[0]) / run.total(order[1]);
  final speed = lead < 0.1
      ? 'No clear difference in speed.'
      : '${order.first.label} finished first by ${(lead * 100).round()}%.';

  final missed = {
    for (final strategy in Strategy.values)
      strategy: run.missedFrames(strategy, frame),
  };
  final smooth = [
    for (final MapEntry(:key, :value) in missed.entries)
      if (value == 0) key,
  ];
  final title = switch (smooth) {
    [_, _, _] => 'All three fit in one frame',
    [] => 'Every strategy missed frames',
    _ => '${smooth.map((s) => s.label).join(' and ')} kept the screen free',
  };
  final text = smooth.length == Strategy.values.length
      ? 'One frame lasts ${frame.toStringAsFixed(1)} ms. $speed'
      : 'Plain Dart froze it for '
            '${writeMilliseconds(run.freeze(Strategy.dart))}. $speed';
  return (title: title, text: text);
}
