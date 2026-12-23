import 'dart:math';

import '../../../runs/document.dart';
import 'blocks.dart';
import 'file_cursor.dart';

/// Which values the file scene shows at each level, and where.
class FileLayout {
  FileLayout(this.document, this.cursor);

  final Document document;
  final FileCursor cursor;

  static const parts = 10;
  static const centerX = Station.file;
  static const partBlocks = 48;
  static const fineBlocks = 192;
  static const shownValues = 32;

  int startOf(int part) => part * document.length ~/ parts;

  int get partLength => startOf(cursor.part + 1) - startOf(cursor.part);

  int get blocks => min(fineBlocks, partLength);

  /// How many values one block stands for.
  int get valuesPerBlock => switch (cursor.level) {
    FileLevel.file => max(1, document.length ~/ parts ~/ partBlocks),
    FileLevel.part => max(1, partLength ~/ blocks),
    _ => 1,
  };

  int valueOfBlock(int block) =>
      startOf(cursor.part) + min(block, blocks - 1) * partLength ~/ blocks;

  /// The first value on the plate of the values level.
  int get firstShown =>
      valueOfBlock(cursor.block).clamp(0, max(0, document.length - 32));

  int get shown => min(shownValues, document.length);

  /// The chosen value, or one near the middle of those shown.
  int get value {
    final first = firstShown;
    final chosen = cursor.value;
    return chosen != null && chosen >= first && chosen < first + shown
        ? chosen
        : first + min(13, shown - 1);
  }

  (double, double) partCenter(int part) =>
      (centerX - 1.83 + part % 2 * 3.66, -3.84 + part ~/ 2 * 1.92);

  (double, double) blockCenter(int block) =>
      (centerX - 3.3 + block % 12 * 0.6, -4.5 + block ~/ 12 * 0.6);

  (double, double) valueCenter(int place) =>
      (centerX - 2.7 + place % 4 * 1.8, -4.2 + place ~/ 4 * 1.2);
}
