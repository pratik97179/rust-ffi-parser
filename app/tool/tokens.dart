import 'dart:convert';
import 'dart:io';

const _folder = 'lib/ui/system/foundations/tokens';

/// Writes `tokens.dart` from `tokens.json`, the only source of design values.
///
/// Run it from `app/`: `dart tool/tokens.dart`.
void main() {
  final source = _map(
    jsonDecode(File('$_folder/tokens.json').readAsStringSync()),
  );
  final raw = _map(_map(source['primitive'])['color']);
  final semantic = _map(source['semantic']);

  String color(Object? alias) {
    final name = '$alias'.replaceAll(RegExp('[{}]'), '');
    final hex = raw[name] ?? (throw FormatException('Unknown color $alias'));
    return 'Color(0xFF${'$hex'.substring(1).toUpperCase()})';
  }

  String text(Object? style) {
    final s = _map(style);
    return '${s['size']}, ${s['line']}, ${s['weight']}, ${s['tracking']}';
  }

  final output =
      StringBuffer('''
// Generated from tokens.json by tool/tokens.dart. Do not edit.
import 'package:flutter/widgets.dart';

''')
        ..write(_enum('Tone', 'color', 'Color', _map(semantic['color']), color))
        ..write('''
/// What a piece of text is for. Tracking is a share of the text size.
enum TextRole {
${_values(_map(semantic['text']), text)}

  const TextRole(this.size, this.line, this.weight, this.tracking);

  final double size;
  final double line;
  final int weight;
  final double tracking;
}

''')
        ..write(
          _enum('Space', 'pixels', 'double', _map(semantic['space']), _text),
        )
        ..write(
          _enum('Round', 'pixels', 'double', _map(semantic['round']), _text),
        )
        ..write(
          _enum('Extent', 'pixels', 'double', _map(semantic['size']), _text),
        )
        ..write('''
/// How something moves. Every animation uses one of these.
enum Spring {
${_values(_map(source['springs']), (s) => '${_map(s)['ms']}, ${_map(s)['bounce']}')}

  const Spring(this.milliseconds, this.bounce);

  final int milliseconds;
  final double bounce;
}
''');
  final file = File('$_folder/tokens.dart')..writeAsStringSync('$output');
  Process.runSync('dart', ['format', file.path]);
}

String _enum(
  String name,
  String field,
  String type,
  Map<String, Object?> values,
  String Function(Object?) write,
) =>
    '''
enum $name {
${_values(values, write)}

  const $name(this.$field);

  final $type $field;
}

''';

String _values(Map<String, Object?> values, String Function(Object?) write) =>
    '${[for (final MapEntry(:key, :value) in values.entries) '  ${_camel(key)}(${write(value)})'].join(',\n')};';

String _camel(String name) => name.replaceAllMapped(
  RegExp('-([a-z])'),
  (match) => match[1]!.toUpperCase(),
);

String _text(Object? value) => '$value';

Map<String, Object?> _map(Object? value) => value! as Map<String, Object?>;
