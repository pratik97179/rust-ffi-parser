import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:json_bench_data/generator.dart';
import 'package:json_bench_data/spec.dart';

/// The sizes a person can choose, smallest first. They name documents of the
/// benchmark.
const documentSizes = [
  (id: 'size-1k', label: '1 KB', short: '1K'),
  (id: 'size-4k', label: '4 KB', short: '4K'),
  (id: 'size-16k', label: '16 KB', short: '16K'),
  (id: 'size-64k', label: '64 KB', short: '64K'),
  (id: 'size-256k', label: '256 KB', short: '256K'),
  (id: 'size-1m', label: '1 MB', short: '1M'),
  (id: 'size-4m', label: '4 MB', short: '4M'),
  (id: 'size-16m', label: '16 MB', short: '16M'),
];

enum ValueKind { text, number, other }

/// One value inside a document.
class DocumentValue {
  DocumentValue(this.path, Object? value)
    : text = jsonEncode(value),
      kind = switch (value) {
        String _ => ValueKind.text,
        num _ => ValueKind.number,
        _ => ValueKind.other,
      };

  /// How code reaches it, such as `[3].details.items[2].price`.
  final String path;

  /// The value as JSON. Escapes in the document may be written differently.
  final String text;

  final ValueKind kind;
}

/// A document of the benchmark, with an index that finds any value without
/// decoding all of it.
class Document {
  Document._(this.bytes, this._starts, this._firstValues);

  /// Generates the document called [id] away from the main isolate, and checks
  /// it against the lock.
  static Future<Document> load(String id) async {
    const folder = 'packages/json_bench_data';
    final spec = await rootBundle.loadString('$folder/datasets.json');
    final lock = await rootBundle.loadString('$folder/datasets.lock.json');
    return Isolate.run(() {
      final dataset = parseSpec(spec).singleWhere((d) => d.id == id);
      final bytes = generate(dataset);
      final locked = jsonDecode(lock) as Map;
      if ((locked[id] as Map)['sha256'] != '${sha256.convert(bytes)}') {
        throw StateError('$id differs from the lock');
      }
      return Document._index(bytes);
    });
  }

  factory Document._index(Uint8List bytes) {
    final starts = <int>[];
    final firstValues = <int>[0];
    var depth = 0;
    var isText = false;
    for (var i = 1; i < bytes.length - 1; i++) {
      final byte = bytes[i];
      if (isText) {
        if (byte == _backslash) i++;
        if (byte == _quote) isText = false;
      } else if (byte == _quote) {
        isText = true;
      } else if (byte == _openBrace || byte == _openBracket) {
        if (depth++ == 0) starts.add(i);
      } else if (byte == _closeBrace || byte == _closeBracket) {
        if (--depth > 0) continue;
        final record = _decode(bytes, starts.last, i + 1);
        firstValues.add(firstValues.last + _count(record));
      }
    }
    return Document._(
      bytes,
      Int32List.fromList([...starts, bytes.length]),
      Int32List.fromList(firstValues),
    );
  }

  static const _quote = 0x22, _backslash = 0x5c;
  static const _openBrace = 0x7b, _closeBrace = 0x7d;
  static const _openBracket = 0x5b, _closeBracket = 0x5d;

  final Uint8List bytes;

  /// Where each record starts, and the end of the document.
  final Int32List _starts;

  /// The number of values before each record, and in the whole document.
  final Int32List _firstValues;

  /// Values that were asked for before. Scenes ask for the same ones in every
  /// frame, and finding one means decoding its record.
  final _known = <int, DocumentValue>{};
  static const _mostKnown = 4096;

  int _record = -1;
  var _values = const <DocumentValue>[];

  /// The number of texts, numbers, booleans and nulls.
  int get length => _firstValues.last;

  DocumentValue operator [](int index) {
    final known = _known[index];
    if (known != null) return known;
    if (_known.length >= _mostKnown) _known.clear();
    return _known[index] = _find(index);
  }

  DocumentValue _find(int index) {
    var low = 0, high = _firstValues.length - 2;
    while (low < high) {
      final middle = (low + high + 1) ~/ 2;
      if (_firstValues[middle] <= index) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    if (low != _record) {
      // The byte before the next record is a comma or the closing bracket.
      final end = _starts[low + 1] - 1;
      _record = low;
      _values = [..._walk('[$low]', _decode(bytes, _starts[low], end))];
    }
    return _values[index - _firstValues[low]];
  }

  static Object? _decode(Uint8List bytes, int start, int end) =>
      jsonDecode(utf8.decode(Uint8List.sublistView(bytes, start, end)));

  static int _count(Object? value) => switch (value) {
    final Map<String, dynamic> map => map.values.fold(
      0,
      (sum, child) => sum + _count(child),
    ),
    final List<dynamic> list => list.fold(
      0,
      (sum, child) => sum + _count(child),
    ),
    _ => 1,
  };

  static Iterable<DocumentValue> _walk(String path, Object? value) sync* {
    switch (value) {
      case final Map<String, dynamic> map:
        for (final MapEntry(:key, :value) in map.entries) {
          yield* _walk('$path.$key', value);
        }
      case final List<dynamic> list:
        for (final (index, child) in list.indexed) {
          yield* _walk('$path[$index]', child);
        }
      default:
        yield DocumentValue(path, value);
    }
  }
}
