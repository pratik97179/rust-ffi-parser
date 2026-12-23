import '../../runs/quick_run.dart';
import '../../runs/strategy.dart';
import 'wording.dart';

/// Everything the project measures about a decode.
enum Measurement {
  total('Time to finish', isTime: true),
  decoding('Decoding only', isTime: true),
  freeze('Longest freeze', isTime: true),
  missed('Missed frames'),
  memory('Peak memory'),
  rustMemory('Rust memory'),
  throughput('MB per second');

  const Measurement(this.label, {this.isTime = false});

  final String label;
  final bool isTime;

  /// Null when the open app cannot measure it.
  double? of(QuickRun run, Strategy strategy, {required double frame}) =>
      switch (this) {
        total => run.total(strategy),
        decoding => run.decoding(strategy),
        freeze => run.freeze(strategy),
        missed => run.missedFrames(strategy, frame).toDouble(),
        throughput => run.throughput(strategy),
        memory || rustMemory => null,
      };

  String write(double? value) => switch (value) {
    null => noValue,
    _ when isTime => writeMilliseconds(value),
    _ when this == missed => '${value.round()}',
    _ => writeNumber(value),
  };

  /// The strategy that is ahead by at least a tenth, if there is one.
  Strategy? leader(QuickRun run, {required double frame}) {
    final values = {
      for (final strategy in Strategy.values)
        strategy: of(run, strategy, frame: frame),
    };
    if (values.containsValue(null)) return null;
    final sign = this == throughput ? -1 : 1;
    final order = [...Strategy.values]
      ..sort((a, b) => (values[a]! * sign).compareTo(values[b]! * sign));
    final first = values[order[0]]!, second = values[order[1]]!;
    final isAhead = this == missed
        ? first != second
        : (1 - first / second).abs() >= 0.1;
    return isAhead ? order.first : null;
  }
}
