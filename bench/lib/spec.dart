import 'dart:convert';
import 'dart:io';

/// Which kinds of value a document contains.
enum ValueMix { mixed, numeric, ascii, escaped }

/// The structure of every record in a document.
class Shape {
  const Shape({
    required this.depth,
    required this.items,
    required this.fields,
    required this.values,
  });

  /// Nested levels in one record: `depth - 1` objects, then one array.
  /// The array that holds the records is not counted.
  final int depth;

  /// Values in the array at the deepest level.
  final int items;

  /// Fields in every object, including the one that holds the next level.
  final int fields;

  final ValueMix values;

  Map<String, Object> toJson() => {
    'depth': depth,
    'items': items,
    'fields': fields,
    'values': values.name,
  };
}

class Dataset {
  const Dataset({
    required this.id,
    required this.bytes,
    required this.shape,
    required this.seed,
  });

  final String id;
  final int bytes;
  final Shape shape;
  final int seed;

  String get fileName => '$id.json';
}

List<Dataset> loadSpec(File file) => parseSpec(file.readAsStringSync());

/// Lists every dataset in the spec: one per size, then one per variation and
/// shape size.
List<Dataset> parseSpec(String source) {
  final json = jsonDecode(source) as Map<String, Object?>;
  final baseSeed = json['seed']! as int;
  final reference = json['reference']! as Map<String, Object?>;
  final sizes = (json['sizes']! as Map<String, Object?>).cast<String, int>();
  final shapeSizes = (json['shapeSizes']! as List<Object?>).cast<String>();
  final variations = json['variations']! as Map<String, Object?>;

  Dataset dataset(String id, String size, Map<String, Object?> shape) =>
      Dataset(
        id: id,
        bytes: sizes[size]!,
        shape: Shape(
          depth: shape['depth']! as int,
          items: shape['items']! as int,
          fields: shape['fields']! as int,
          values: ValueMix.values.byName(shape['values']! as String),
        ),
        seed: _seedFor(id, baseSeed),
      );

  return [
    for (final size in sizes.keys) dataset('size-$size', size, reference),
    for (final MapEntry(key: factor, value: levels) in variations.entries)
      for (final level in levels! as List<Object?>)
        for (final size in shapeSizes)
          dataset('$factor-$level-$size', size, {...reference, factor: level}),
  ];
}

/// Derived from the id, so adding a dataset never changes the others.
int _seedFor(String id, int baseSeed) {
  // 64-bit FNV-1a. Integer overflow wraps on the Dart VM.
  var hash = 0xcbf29ce484222325;
  for (final unit in id.codeUnits) {
    hash = (hash ^ unit) * 0x100000001b3;
  }
  return hash ^ baseSeed;
}
