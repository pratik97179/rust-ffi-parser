import 'dart:convert';
import 'dart:io';

import 'package:json_bench_data/schema.dart';

/// Sends progress to the launcher. Each event is one synchronous write, so no
/// work is left over that could land inside a later sample.
class EventLog {
  const EventLog(this._job);

  final Job _job;

  /// Reports a finished step. Must not be called while a sample is timed or a
  /// request is running.
  void step(String name, [Map<String, Object?> details = const {}]) {
    if (_job.logSteps) _write(name, details);
  }

  /// Reports the end of the launch. Always sent, because the launcher waits
  /// for it.
  void end(String name, [Map<String, Object?> details = const {}]) =>
      _write(name, details);

  void _write(String name, Map<String, Object?> details) {
    final event = {'launch': _job.launch, 'event': name, ...details};
    final line = '$eventPrefix${jsonEncode(event)}';
    if (Platform.isAndroid) {
      // Goes to the system log, which the launcher follows.
      // ignore: avoid_print
      print(line);
    } else {
      stderr.writeln(line);
    }
  }
}
