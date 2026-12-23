import '../../strategies/stages.dart';

/// Shown where a number is missing.
const noValue = '-';

/// Large numbers lose their decimals, so that values stay short.
String writeNumber(double value) => switch (value) {
  >= 100 => writeCount(value.round()),
  >= 10 => value.toStringAsFixed(1),
  >= 1 => value.toStringAsFixed(2),
  _ => value.toStringAsFixed(3),
};

String writeMilliseconds(double value) => '${writeNumber(value)} ms';

/// Writes a whole number with commas.
String writeCount(int value) =>
    '$value'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');

extension StageWording on Stage {
  String get label => switch (this) {
    Stage.utf8 => 'Text decode',
    Stage.json => 'JSON decode',
    Stage.copyIn => 'Copy in',
    Stage.parse => 'Rust parse',
    Stage.encode => 'Write buffer',
    Stage.dropTree => 'Free tree',
    Stage.build => 'Build objects',
    Stage.free => 'Free buffer',
    Stage.send => 'Send',
    Stage.queue => 'Wait for worker',
    Stage.copyBack => 'Copy result',
    Stage.receive => 'Receive',
  };
}
