import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import '../native/bindings.dart';
import 'stages.dart';

/// Turns UTF-8 JSON text into Dart objects on the calling isolate, and adds the
/// time of each step to `stages`.
typedef Decoder = Object? Function(Uint8List bytes, [Stages? stages]);

typedef _Request = (int id, Uint8List bytes, bool timed);
typedef _Response = (
  int id,
  Object? value,
  Object? error,
  StackTrace? stack,
  _Timing? timing,
);

/// When the worker started and finished decoding, and its stages in between.
typedef _Timing = (int started, Int64List stages, int finished);

class _Pending {
  _Pending(this.stages);

  final Completer<Object?> completer = Completer();
  final Stages? stages;

  /// When the copy to the worker was finished.
  int sentAt = 0;

  Object? value;
  int decodedAt = 0;
  int receivedAt = 0;
}

/// One long-lived isolate that decodes requests in the order they arrive.
class DecodeWorker {
  DecodeWorker._() {
    _fromWorker.handler = _receive;
  }

  /// Starts an isolate that uses [decoder], which must be a top-level or
  /// static function.
  static Future<DecodeWorker> start(Decoder decoder) async {
    final worker = DecodeWorker._();
    final port = worker._fromWorker.sendPort;
    try {
      // The exit message arrives after every response from the isolate.
      await Isolate.spawn(
        _serve,
        (port, decoder),
        onExit: port,
        debugName: 'decode-worker',
      );
      worker._toWorker = await worker._ready.future;
    } catch (_) {
      worker._fromWorker.close();
      rethrow;
    }
    return worker;
  }

  final _fromWorker = RawReceivePort();
  final _ready = Completer<SendPort>();
  final _exited = Completer<void>();
  final _pending = <int, _Pending>{};
  late final SendPort _toWorker;
  int _nextId = 0;
  bool _closed = false;

  /// Decodes [bytes] on the worker. A [FormatException] means they are not
  /// valid JSON.
  ///
  /// With [stages], the result is held back until the worker has reported its
  /// last time. The stages end when the result arrives.
  Future<Object?> decode(Uint8List bytes, [Stages? stages]) {
    if (_closed) return Future.error(StateError('The worker has stopped'));
    final id = _nextId++;
    final pending = _pending[id] = _Pending(stages);
    stages?.begin();
    _toWorker.send((id, bytes, stages != null));
    if (stages != null) {
      stages.end(Stage.send);
      pending.sentAt = nowNs();
    }
    return pending.completer.future;
  }

  /// Finishes the requests already sent, then stops the isolate.
  Future<void> close() {
    if (!_closed) {
      _closed = true;
      _toWorker.send(null);
    }
    return _exited.future;
  }

  void _receive(Object? message) {
    switch (message) {
      case SendPort port:
        _ready.complete(port);
      case (
        int id,
        Object? value,
        Object? error,
        StackTrace? stack,
        _Timing? timing,
      ):
        if (error != null) {
          _pending.remove(id)!.completer.completeError(error, stack);
        } else if (timing == null) {
          _pending.remove(id)!.completer.complete(value);
        } else {
          final (started, stages, finished) = timing;
          final pending = _pending[id]!
            ..receivedAt = nowNs()
            ..value = value
            ..decodedAt = finished;
          pending.stages!
            ..add(Stage.queue, _atLeastZero(started - pending.sentAt))
            ..addAll(stages);
        }
      case (int id, int copiedAt):
        final pending = _pending.remove(id);
        // A request that failed was already answered.
        if (pending == null) return;
        // The result can arrive before the worker has read its clock again.
        final copied = copiedAt < pending.receivedAt
            ? copiedAt
            : pending.receivedAt;
        pending.stages!
          ..add(Stage.copyBack, copied - pending.decodedAt)
          ..add(Stage.receive, pending.receivedAt - copied)
          ..finishedAt = pending.receivedAt;
        pending.completer.complete(pending.value);
      case null:
        _stopped();
    }
  }

  void _stopped() {
    _closed = true;
    _fromWorker.close();
    final error = StateError('The worker stopped before it answered');
    if (!_ready.isCompleted) _ready.completeError(error);
    for (final pending in _pending.values) {
      pending.completer.completeError(error);
    }
    _pending.clear();
    _exited.complete();
  }
}

/// The worker can begin before the sender has read its clock again.
int _atLeastZero(int value) => value < 0 ? 0 : value;

void _serve((SendPort, Decoder) setup) {
  final (toMain, decoder) = setup;
  final requests = RawReceivePort();
  requests.handler = (_Request? request) {
    if (request == null) {
      requests.close();
      return;
    }
    toMain.send(_answer(request, decoder));
    final (id, _, timed) = request;
    // A second message, because sending the first one takes time itself.
    if (timed) toMain.send((id, nowNs()));
  };
  toMain.send(requests.sendPort);
}

_Response _answer(_Request request, Decoder decoder) {
  final (id, bytes, timed) = request;
  try {
    if (!timed) return (id, decoder(bytes), null, null, null);
    final started = nowNs();
    final stages = Stages();
    final value = decoder(bytes, stages);
    return (id, value, null, null, (started, stages.times, nowNs()));
  } on FormatException catch (error, stack) {
    // The exception holds the whole document, which is not worth copying back.
    return (
      id,
      null,
      FormatException(error.message, null, error.offset),
      stack,
      null,
    );
  } catch (error, stack) {
    return (id, null, RemoteError('$error', '$stack'), stack, null);
  }
}
