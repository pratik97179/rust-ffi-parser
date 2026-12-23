import 'package:flutter/widgets.dart';

import '../foundations/tokens/tokens.dart';

/// The background of a line in a list or table. A selected line is filled up
/// to both edges of the sheet around it.
BoxDecoration rowDecoration({required bool isSelected, bool isFirst = false}) {
  final fill = Tone.well.color;
  return BoxDecoration(
    color: isSelected ? fill : null,
    border: isFirst ? null : Border(top: BorderSide(color: Tone.line.color)),
    boxShadow: [
      if (isSelected)
        for (final side in const [-1, 1])
          BoxShadow(color: fill, offset: Offset(side * Space.edge.pixels, 0)),
    ],
  );
}
