import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

import 'random.dart';
import 'spec.dart';

enum _Kind { integer, decimal, boolean, timestamp, name, title, note, code }

/// Kinds repeat in this order across the fields of an object.
const _kinds = {
  ValueMix.mixed: [
    _Kind.integer,
    _Kind.name,
    _Kind.timestamp,
    _Kind.decimal,
    _Kind.boolean,
    _Kind.note,
    _Kind.integer,
  ],
  ValueMix.numeric: [_Kind.integer, _Kind.decimal],
  ValueMix.ascii: [_Kind.name, _Kind.title, _Kind.timestamp, _Kind.code],
  ValueMix.escaped: [_Kind.note],
};

const _fieldNames = {
  _Kind.integer: ['id', 'count', 'views', 'stock'],
  _Kind.decimal: ['price', 'rating', 'weight', 'total'],
  _Kind.boolean: ['active', 'verified', 'visible', 'archived'],
  _Kind.timestamp: ['createdAt', 'updatedAt', 'publishedAt', 'expiresAt'],
  _Kind.name: ['name', 'owner', 'author', 'contact'],
  _Kind.title: ['title', 'summary', 'category', 'subject'],
  _Kind.note: ['note', 'comment', 'address', 'message'],
  _Kind.code: ['code', 'sku', 'region', 'token'],
};

const _names = [
  'Asha Rao', 'Ben Carter', 'Chen Wei', 'Dana Hill', 'Elif Kaya',
  'Femi Ade', 'Grace Kim', 'Hugo Diaz', 'Ines Costa', 'Jonas Berg', //
];
const _words = [
  'amber', 'basket', 'copper', 'delta', 'ember', 'forest', 'garden',
  'harbor', 'island', 'jacket', 'kettle', 'ladder', 'market', 'needle', //
];

/// Already written as JSON text. Each contains an escape or non-ASCII letter.
const _specialWords = [
  r'caf\u00e9', 'Zürich', r'line\nbreak', r'\"quoted\"', '東京', r'a\\b',
  'São Paulo', r'tab\there', 'naïve', '🙂', r'\ud83d\ude80', 'Łódź', //
];

/// Text added to a string to reach the exact document size.
const _asciiFill = ['a', 'e', 'i', 'n', 'o', 'r', 's', 't'];
const _specialFill = ['é', 'ü', 'ñ', r'\n', r'\"', r'\\'];

/// Digits a decimal can carry and still be exact in every correct parser.
const _maxDigits = 15;

/// How many records at the end share the bytes needed to reach the target.
const _paddedRecords = 32;

/// Builds the document for [dataset]. Its length is exactly `dataset.bytes`.
Uint8List generate(Dataset dataset) {
  final writer = _RecordWriter(dataset);
  final output = BytesBuilder(copy: false)..addByte(_openBracket);
  final waiting = Queue<_Record>();
  var used = 2; // The brackets around the document.
  var count = 0;

  while (true) {
    final record = writer.next();
    final size = record.length + (count == 0 ? 0 : 1);
    if (used + size > dataset.bytes) break;
    waiting.add(record);
    used += size;
    count++;
    if (waiting.length > _paddedRecords) {
      output.add(waiting.removeFirst().encode());
      output.addByte(_comma);
    }
  }
  if (count == 0) {
    throw StateError('${dataset.id}: one record does not fit the target size');
  }

  _pad(dataset, waiting, dataset.bytes - used, writer.random);
  while (waiting.isNotEmpty) {
    output.add(waiting.removeFirst().encode());
    if (waiting.isNotEmpty) output.addByte(_comma);
  }
  output.addByte(_closeBracket);

  final bytes = output.takeBytes();
  if (bytes.length != dataset.bytes) {
    throw StateError('${dataset.id}: got ${bytes.length} bytes');
  }
  return bytes;
}

const _openBracket = 0x5b;
const _closeBracket = 0x5d;
const _comma = 0x2c;

/// Spreads [missing] bytes evenly over the values that can grow.
void _pad(
  Dataset dataset,
  Iterable<_Record> records,
  int missing,
  SplitMix64 random,
) {
  final open = [
    for (final record in records)
      for (final value in record.growable)
        if (value.room > 0) value,
  ];
  var left = missing;
  while (left > 0 && open.isNotEmpty) {
    for (final value in [...open]) {
      if (left == 0) break;
      final added = value.grow(left, random);
      left -= added;
      if (value.room == 0 || added == 0) open.remove(value);
    }
  }
  if (left > 0) {
    throw StateError('${dataset.id}: $left bytes could not be filled');
  }
}

/// One record as text pieces. Some pieces can grow to reach the target size.
class _Record {
  final List<Object> _pieces = [];
  int length = 0;

  void text(String value) {
    _pieces.add(value);
    length += utf8.encode(value).length;
  }

  void growing(_Growable value) {
    _pieces.add(value);
    length += utf8.encode(value.text).length;
  }

  Iterable<_Growable> get growable => _pieces.whereType<_Growable>();

  Uint8List encode() => utf8.encode(_pieces.join());
}

/// The inside of a string, or a decimal number.
class _Growable {
  _Growable.string(this.text, {required bool special})
    : _fill = special ? _specialFill : _asciiFill,
      room = 1 << 62;

  _Growable.decimal(this.text)
    : _fill = null,
      room = _maxDigits - (text.length - 1);

  String text;
  int room;
  final List<String>? _fill;

  /// Adds one character of at most [limit] bytes. Returns the bytes added.
  int grow(int limit, SplitMix64 random) {
    final fill = _fill;
    // A final digit from 1 to 9 keeps the number in its shortest form.
    var added = fill == null ? '${random.between(1, 9)}' : random.pick(fill);
    if (utf8.encode(added).length > limit) added = random.pick(_asciiFill);
    text += added;
    final size = utf8.encode(added).length;
    room -= size;
    return size;
  }

  @override
  String toString() => text;
}

class _RecordWriter {
  _RecordWriter(this.dataset) : random = SplitMix64(dataset.seed);

  final Dataset dataset;
  final SplitMix64 random;
  int _records = 0;

  Shape get _shape => dataset.shape;

  /// `{fields..., "details": {fields..., "items": [values...]}}`
  _Record next() {
    final record = _Record();
    final objects = _shape.depth - 1;
    final values = _shape.fields - 1;
    final kinds = _kinds[_shape.values]!;
    // Narrow objects cannot hold every kind, so the kinds continue from one
    // object to the next. Wider objects all start with the same field.
    var slot = values < kinds.length ? _records * objects * values : 0;

    for (var level = 0; level < objects; level++) {
      record.text('{');
      final used = <_Kind, int>{};
      for (var i = 0; i < values; i++, slot++) {
        final kind = kinds[slot % kinds.length];
        record.text('"${_fieldName(kind, used)}":');
        _value(record, kind);
        record.text(',');
      }
      record.text(level == objects - 1 ? '"items":[' : '"details":');
    }
    for (var i = 0; i < _shape.items; i++) {
      if (i > 0) record.text(',');
      _value(record, kinds[(_records + i) % kinds.length]);
    }
    record.text(']${'}' * objects}');
    _records++;
    return record;
  }

  /// Numbers names once a kind runs out of them, so none repeats in an object.
  String _fieldName(_Kind kind, Map<_Kind, int> used) {
    final names = _fieldNames[kind]!;
    final index = used.update(kind, (count) => count + 1, ifAbsent: () => 0);
    final round = index ~/ names.length;
    return '${names[index % names.length]}${round == 0 ? '' : round + 1}';
  }

  void _value(_Record record, _Kind kind) {
    switch (kind) {
      case _Kind.integer:
        // Mostly small numbers, with some the size of database ids.
        final digits = random.pick(const [2, 3, 4, 5, 6, 10]);
        record.text('${random.between(1, 9)}${_digits(digits - 1)}');
      case _Kind.decimal:
        final sign = random.below(8) == 0 ? '-' : '';
        final whole = random.between(1, 999);
        record.text(sign);
        record.growing(
          _Growable.decimal('$whole.${_digits(1)}${random.between(1, 9)}'),
        );
      case _Kind.boolean:
        record.text(random.pick(const ['true', 'false', 'true', 'null']));
      case _Kind.timestamp:
        String two(int low, int high) =>
            '${random.between(low, high)}'.padLeft(2, '0');
        record.text(
          '"20${two(20, 26)}-${two(1, 12)}-${two(1, 28)}'
          'T${two(0, 23)}:${two(0, 59)}:${two(0, 59)}Z"',
        );
      case _Kind.name:
        _string(record, random.pick(_names));
      case _Kind.title:
        _string(record, '${random.pick(_words)} ${random.pick(_words)}');
      case _Kind.code:
        _string(record, '${random.pick(_words)}-${_digits(4)}');
      case _Kind.note:
        // Notes in mixed documents are mostly plain text, as in real data.
        final special =
            _shape.values == ValueMix.escaped || random.below(4) == 0;
        final word = random.pick(special ? _specialWords : _words);
        _string(record, '${random.pick(_words)} $word', special: special);
    }
  }

  void _string(_Record record, String text, {bool special = false}) {
    record.text('"');
    record.growing(_Growable.string(text, special: special));
    record.text('"');
  }

  String _digits(int count) =>
      [for (var i = 0; i < count; i++) random.below(10)].join();
}
