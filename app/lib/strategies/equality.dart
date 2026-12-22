import 'dart:typed_data';

/// Compares two decoded documents and describes the first difference, or
/// returns null when they are the same.
///
/// The description starts with the place of the difference, where `$` is the
/// whole document.
///
/// The comparison is strict: `1` and `1.0` differ, doubles must have the same
/// bits, and map keys must be in the same order.
String? firstDifference(Object? a, Object? b) {
  switch ((a, b)) {
    case (final Map<String, dynamic> a, final Map<String, dynamic> b):
      if (a.length != b.length) {
        return '\$: ${a.length} fields and ${b.length} fields';
      }
      final others = b.entries.iterator;
      for (final MapEntry(:key, :value) in a.entries) {
        others.moveNext();
        final other = others.current;
        if (key != other.key) return '\$: key "$key" and "${other.key}"';
        final difference = firstDifference(value, other.value);
        if (difference != null) return _within('\$.$key', difference);
      }
      return null;
    case (final List<dynamic> a, final List<dynamic> b):
      if (a.length != b.length) {
        return '\$: ${a.length} items and ${b.length} items';
      }
      for (var i = 0; i < a.length; i++) {
        final difference = firstDifference(a[i], b[i]);
        if (difference != null) return _within('\$[$i]', difference);
      }
      return null;
    case (final double a, final double b):
      if (_bits(a) == _bits(b)) return null;
    case (final int a, final int b):
      if (a == b) return null;
    case (final String a, final String b):
      if (a == b) return null;
    case (final bool a, final bool b):
      if (a == b) return null;
    case (null, null):
      return null;
  }
  return '\$: ${_describe(a)} and ${_describe(b)}';
}

/// Paths are only built once a difference is found.
String _within(String path, String difference) =>
    '$path${difference.substring(1)}';

final _double = Float64List(1);
final _doubleBits = Int64List.sublistView(_double);

int _bits(double value) {
  _double[0] = value;
  return _doubleBits[0];
}

String _describe(Object? value) => switch (value) {
  Map() => 'a map',
  List() => 'a list',
  String(:final length) when length > 40 =>
    'String "${value.substring(0, 40)}..."',
  String() => 'String "$value"',
  _ => '${value.runtimeType} $value',
};
