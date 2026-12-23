import 'dart:convert';
import 'dart:typed_data';

import 'stages.dart';

/// Decodes on the calling isolate with the Dart JSON parser.
Object? decodeWithDart(Uint8List bytes, [Stages? stages]) {
  stages?.begin();
  final text = utf8.decode(bytes);
  stages?.end(Stage.utf8);
  final value = jsonDecode(text);
  stages?.end(Stage.json);
  return value;
}
