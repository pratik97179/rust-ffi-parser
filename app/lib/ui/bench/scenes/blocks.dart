import 'dart:ui';

import '../../../runs/document.dart';
import '../../system/foundations/tokens/tokens.dart';

/// The scenes stand next to each other in one room. These are their centers.
abstract final class Station {
  static const trays = 0.0;
  static const field = 18.0;
  static const layers = 36.0;
  static const file = 54.0;
  static const shelf = 72.0;
}

Color mix(Color a, Color b, double share) => Color.lerp(a, b, share)!;

/// The color of places where nothing stands yet.
final emptyColor = mix(Tone.sheet.color, Tone.ink.color, 0.13);

/// Numbers are lighter and other values darker than text.
Color valueColor(Color base, ValueKind kind) => switch (kind) {
  ValueKind.text => base,
  ValueKind.number => mix(base, Tone.inkInverse.color, 0.26),
  ValueKind.other => mix(base, Tone.shade.color, 0.38),
};

/// Longer values make taller blocks, up to a limit.
double valueHeight(DocumentValue value, {required double rate}) =>
    0.16 + value.text.length.clamp(1, 22) * rate;
