import 'dart:typed_data';

import '../native/bindings.dart';
import '../native/result_reader.dart';

/// Parses with Rust and builds the Dart objects, both on the calling isolate.
Object? decodeWithRust(Uint8List bytes) => decodeNative(bytes, readResult);
