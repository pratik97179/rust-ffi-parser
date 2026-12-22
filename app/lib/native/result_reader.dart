import 'dart:convert';
import 'dart:typed_data';

/// Builds the Dart objects described by a buffer from Rust. The format is
/// defined in `native/src/encode.rs`, and both files must change together.
///
/// Throws a [FormatException] when the buffer is cut off or corrupt.
Object? readResult(Uint8List encoded) {
  final reader = _ResultReader(encoded);
  final value = reader.readValue(0);
  if (reader.remaining != 0) reader.fail('Unexpected bytes after the document');
  return value;
}

/// `serde_json` rejects deeper documents, so a deeper buffer is corrupt.
const _maxDepth = 128;

/// The smallest field: an empty key and a value without content.
const _minFieldBytes = 5;

class _ResultReader {
  _ResultReader(this._bytes) : _data = ByteData.sublistView(_bytes);

  final Uint8List _bytes;
  final ByteData _data;
  int _offset = 0;

  int get remaining => _bytes.length - _offset;

  Object? readValue(int depth) {
    switch (_bytes[_take(1)]) {
      case 0:
        return null;
      case 1:
        return false;
      case 2:
        return true;
      case 3:
        return _data.getInt64(_take(8), Endian.little);
      case 4:
        return _data.getFloat64(_take(8), Endian.little);
      case 5:
        return _readText();
      case 6:
        final count = _readCount(depth, 1);
        final list = List<dynamic>.filled(count, null, growable: true);
        for (var i = 0; i < count; i++) {
          list[i] = readValue(depth + 1);
        }
        return list;
      case 7:
        final count = _readCount(depth, _minFieldBytes);
        final map = <String, dynamic>{};
        for (var i = 0; i < count; i++) {
          final key = _readText();
          map[key] = readValue(depth + 1);
        }
        return map;
      default:
        fail('Unknown value tag');
    }
  }

  /// Rejects a count that cannot fit, before any memory is reserved for it.
  int _readCount(int depth, int minBytesEach) {
    if (depth >= _maxDepth) fail('Too many nested levels');
    final count = _readSize();
    if (count * minBytesEach > remaining) fail('Count exceeds the buffer');
    return count;
  }

  String _readText() {
    final length = _readSize();
    var start = _take(length);
    final end = start + length;
    // The Dart decoder drops a leading byte order mark, but inside a JSON
    // string it is part of the text. A second mark would be dropped too.
    var marks = 0;
    while (end - start >= 3 &&
        _bytes[start] == 0xEF &&
        _bytes[start + 1] == 0xBB &&
        _bytes[start + 2] == 0xBF) {
      marks++;
      start += 3;
    }
    final text = const Utf8Decoder().convert(_bytes, start, end);
    return marks == 0 ? text : '\uFEFF' * marks + text;
  }

  int _readSize() => _data.getUint32(_take(4), Endian.little);

  /// Moves past [count] bytes and returns where they start.
  int _take(int count) {
    if (count > remaining) fail('Buffer is cut off');
    final start = _offset;
    _offset += count;
    return start;
  }

  Never fail(String message) => throw FormatException(message, null, _offset);
}
