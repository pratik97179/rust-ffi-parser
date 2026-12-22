import 'dart:convert';
import 'dart:typed_data';

import 'spec.dart';

/// What a document really contains, measured from its bytes.
class Measurement {
  const Measurement({
    required this.bytes,
    required this.records,
    required this.nodes,
    required this.stringShare,
  });

  final int bytes;
  final int records;

  /// Every object, array and single value.
  final int nodes;

  /// Percent of the bytes inside string values, without field names.
  final double stringShare;

  Map<String, Object> toJson() => {
    'bytes': bytes,
    'records': records,
    'nodes': nodes,
    'stringShare': stringShare,
  };
}

/// A string with the colon that marks a field name, or a number.
final _tokens = RegExp(
  r'"((?:[^"\\]|\\.)*)"(:?)|-?[0-9][0-9.eE+-]*',
  unicode: true,
);
final _surrogateEscape = RegExp(r'\\u[dD][89a-fA-F][0-9a-fA-F]{2}');
final _surrogatePair = RegExp(
  r'\\u[dD][89abAB][0-9a-fA-F]{2}\\u[dD][c-fC-F][0-9a-fA-F]{2}',
);

/// Checks [bytes] against [dataset] and measures them.
///
/// Throws a [FormatException] when the document is not valid JSON, does not
/// have the planned shape, or holds a value that the parsers under comparison
/// are known to treat differently.
Measurement inspect(Dataset dataset, Uint8List bytes) {
  Never fail(String message) =>
      throw FormatException('${dataset.id}: $message');

  if (bytes.length != dataset.bytes) {
    fail('expected ${dataset.bytes} bytes, found ${bytes.length}');
  }
  final text = utf8.decode(bytes);
  final document = jsonDecode(text);
  if (document is! List<Object?> || document.isEmpty) {
    fail('must be an array of records');
  }

  final shape = dataset.shape;
  var nodes = 1;
  var fields = 0;

  /// Visits one value and returns how many levels it contains.
  int visit(Object? value) {
    nodes++;
    var deepest = 0;
    switch (value) {
      case Map<String, Object?>():
        if (value.length != shape.fields) {
          fail('an object has ${value.length} fields, not ${shape.fields}');
        }
        fields += value.length;
        for (final child in value.values) {
          final depth = visit(child);
          if (depth > deepest) deepest = depth;
        }
        return deepest + 1;
      case List<Object?>():
        if (value.length != shape.items) {
          fail('an array has ${value.length} items, not ${shape.items}');
        }
        for (final child in value) {
          final depth = visit(child);
          if (depth > deepest) deepest = depth;
        }
        return deepest + 1;
      default:
        return 0;
    }
  }

  for (final record in document) {
    final depth = visit(record);
    if (depth != shape.depth) {
      fail('a record is $depth levels deep, not ${shape.depth}');
    }
  }

  var names = 0;
  var stringBytes = 0;
  for (final token in _tokens.allMatches(text)) {
    final string = token[1];
    if (string == null) {
      _checkNumber(token[0]!, fail);
    } else if (token[2] == ':') {
      names++;
    } else {
      stringBytes += utf8.encode(string).length;
      if (string.replaceAll(_surrogatePair, '').contains(_surrogateEscape)) {
        fail('unpaired surrogate escape in "$string"');
      }
    }
  }
  // Decoding keeps one of two equal names, so fewer fields than names remain.
  if (names != fields) fail('an object repeats a field name');

  return Measurement(
    bytes: bytes.length,
    records: document.length,
    nodes: nodes,
    stringShare: (stringBytes * 1000 / bytes.length).round() / 10,
  );
}

void _checkNumber(String text, Never Function(String) fail) {
  if (text.contains(RegExp('[.eE]'))) {
    final value = double.parse(text);
    if (value.isInfinite) fail('number $text is out of range');
    if (value == 0 && value.isNegative) fail('negative zero');
  } else {
    if (text == '-0') fail('negative zero');
    if (int.tryParse(text) == null) fail('integer $text exceeds 64 bits');
  }
}
