import 'dart:convert';
import 'dart:typed_data';

/// Decodes on the calling isolate with the Dart JSON parser.
Object? decodeWithDart(Uint8List bytes) => jsonDecode(utf8.decode(bytes));
