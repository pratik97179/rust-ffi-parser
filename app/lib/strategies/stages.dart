import 'dart:typed_data';

import '../native/bindings.dart';

/// One step on the way from bytes to finished objects.
enum Stage {
  /// The Dart text decoder.
  utf8,

  /// The Dart JSON parser, which also builds the objects.
  json,

  /// Copying the document into native memory.
  copyIn,

  /// The Rust parser.
  parse,

  /// Writing the flat buffer.
  encode,

  /// Releasing the tree that the Rust parser built.
  dropTree,

  /// Building Dart objects from the flat buffer.
  build,

  /// Releasing native memory.
  free,

  /// Copying the document to the worker.
  send,

  /// Waiting for the worker to begin.
  queue,

  /// Copying the finished objects back, on the worker.
  copyBack,

  /// Waiting for the main isolate to take the result.
  receive,
}

/// Adds up the time spent in each [Stage] over one or more documents.
class Stages {
  final Int64List times = Int64List(Stage.values.length);
  int _last = 0;

  /// When the result arrived, if that was before the decoder returned. The
  /// worker needs one more message to report its last time.
  int? finishedAt;

  /// Starts the first stage.
  void begin() => _last = nowNs();

  /// Ends the running stage and starts the next one.
  void end(Stage stage) {
    final now = nowNs();
    times[stage.index] += now - _last;
    _last = now;
  }

  /// Adds time that was measured elsewhere.
  void add(Stage stage, int nanoseconds) => times[stage.index] += nanoseconds;

  void addAll(Int64List others) {
    for (var i = 0; i < times.length; i++) {
      times[i] += others[i];
    }
  }
}
