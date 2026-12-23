// Generated from tokens.json by tool/tokens.dart. Do not edit.
import 'package:flutter/widgets.dart';

enum Tone {
  room(Color(0xFFD5CDEC)),
  sheet(Color(0xFFFBF9FF)),
  well(Color(0xFFE9E4F5)),
  line(Color(0xFFE2DCF0)),
  handle(Color(0xFFB9ADD8)),
  ink(Color(0xFF21123F)),
  inkSoft(Color(0xFF51427A)),
  inkInverse(Color(0xFFFFFFFF)),
  shade(Color(0xFF000000)),
  accent(Color(0xFFFF5A2B)),
  seriesFirst(Color(0xFF4A2FC0)),
  seriesSecond(Color(0xFF0F9F8A)),
  seriesThird(Color(0xFFC4155A));

  const Tone(this.color);

  final Color color;
}

/// What a piece of text is for. Tracking is a share of the text size.
enum TextRole {
  title(25, 1.06, 800, -0.035),
  measure(16, 1.25, 800, -0.02),
  heading(13.5, 1.35, 700, -0.01),
  body(14, 1.35, 500, 0),
  label(13.5, 1.35, 500, 0),
  figure(13.5, 1.35, 700, 0),
  note(12.5, 1.3, 500, 0),
  mark(11.5, 1.2, 600, 0),
  badge(10.5, 1, 800, 0),
  tag(12.5, 1.15, 600, 0),
  tagLarge(17, 1.15, 800, -0.02),
  glyph(23, 1.1, 700, 0);

  const TextRole(this.size, this.line, this.weight, this.tracking);

  final double size;
  final double line;
  final int weight;
  final double tracking;
}

enum Space {
  hug(4),
  near(8),
  group(12),
  edge(16),
  block(20);

  const Space(this.pixels);

  final double pixels;
}

enum Round {
  mark(5),
  tag(7),
  sheet(22),
  pill(999);

  const Round(this.pixels);

  final double pixels;
}

enum Extent {
  hairline(1),
  meterThin(7),
  meter(17),
  badge(16),
  bar(18),
  rowTight(21),
  row(28),
  numberColumn(20),
  keyColumn(26),
  sizeColumn(52),
  valueColumn(64),
  controlCompact(32),
  control(36),
  target(44),
  dial(56),
  panel(400),
  wide(700);

  const Extent(this.pixels);

  final double pixels;
}

/// How something moves. Every animation uses one of these.
enum Spring {
  snappy(280, 0.2),
  liquid(420, 0.12),
  gentle(450, 0);

  const Spring(this.milliseconds, this.bounce);

  final int milliseconds;
  final double bounce;
}
