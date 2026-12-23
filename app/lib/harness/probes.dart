import 'dart:async';
import 'dart:isolate';

import '../native/bindings.dart';

/// Finds the longest time that the main isolate could not run other work.
///
/// It sends itself a message, and sends the next one when that arrives. The
/// time between two arrivals is the time that anything else took.
class Heartbeat {
  Heartbeat() {
    _port.handler = _beat;
  }

  final _port = RawReceivePort();
  int _last = 0;
  int _longest = 0;
  bool _running = false;
  Completer<int>? _next;

  void start() {
    _running = true;
    _last = nowNs();
    _port.sendPort.send(null);
  }

  /// Forgets earlier gaps. Call it right before the work.
  void reset() {
    _longest = 0;
    _last = nowNs();
  }

  /// The longest gap since [reset], including the one that is still open.
  Future<int> takeLongest() => (_next = Completer()).future;

  /// Stops after the message that is already on its way.
  Future<void> pause() async {
    _running = false;
    await takeLongest();
  }

  void close() => _port.close();

  void _beat(Object? _) {
    final now = nowNs();
    final gap = now - _last;
    if (gap > _longest) _longest = gap;
    _last = now;
    if (_running) _port.sendPort.send(null);
    final next = _next;
    if (next != null) {
      _next = null;
      next.complete(_longest);
    }
  }
}

/// Keeps the main isolate busy.
void stall(Duration duration) {
  final end = nowNs() + duration.inMicroseconds * 1000;
  while (nowNs() < end) {}
}
