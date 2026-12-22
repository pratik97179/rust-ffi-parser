import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

/// Turns UTF-8 JSON text into Dart objects on the calling isolate.
typedef Decoder = Object? Function(Uint8List bytes);

typedef _Request = (int id, Uint8List bytes);
typedef _Response = (int id, Object? value, Object? error, StackTrace? stack);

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
  final _pending = <int, Completer<Object?>>{};
  late final SendPort _toWorker;
  int _nextId = 0;
  bool _closed = false;

  /// Decodes [bytes] on the worker. A [FormatException] means they are not
  /// valid JSON.
  Future<Object?> decode(Uint8List bytes) {
    if (_closed) return Future.error(StateError('The worker has stopped'));
    final id = _nextId++;
    final completer = Completer<Object?>();
    _pending[id] = completer;
    _toWorker.send((id, bytes));
    return completer.future;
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
      case (int id, Object? value, Object? error, StackTrace? stack):
        final completer = _pending.remove(id)!;
        if (error == null) {
          completer.complete(value);
        } else {
          completer.completeError(error, stack);
        }
      case null:
        _stopped();
    }
  }

  void _stopped() {
    _closed = true;
    _fromWorker.close();
    final error = StateError('The worker stopped before it answered');
    if (!_ready.isCompleted) _ready.completeError(error);
    for (final completer in _pending.values) {
      completer.completeError(error);
    }
    _pending.clear();
    _exited.complete();
  }
}

void _serve((SendPort, Decoder) setup) {
  final (toMain, decoder) = setup;
  final requests = RawReceivePort();
  requests.handler = (_Request? request) {
    if (request == null) {
      requests.close();
      return;
    }
    toMain.send(_answer(request, decoder));
  };
  toMain.send(requests.sendPort);
}

_Response _answer(_Request request, Decoder decoder) {
  final (id, bytes) = request;
  try {
    return (id, decoder(bytes), null, null);
  } on FormatException catch (error, stack) {
    // The exception holds the whole document, which is not worth copying back.
    return (
      id,
      null,
      FormatException(error.message, null, error.offset),
      stack,
    );
  } catch (error, stack) {
    return (id, null, RemoteError('$error', '$stack'), stack);
  }
}
