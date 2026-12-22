import 'dart:typed_data';

import '../native/bindings.dart';
import '../native/result_reader.dart';
import 'stages.dart';

/// Parses with Rust and builds the Dart objects, both on the calling isolate.
Object? decodeWithRust(Uint8List bytes, [Stages? stages]) =>
    decodeNative(bytes, readResult, stages);
