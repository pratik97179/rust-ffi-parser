import 'dart:convert';
import 'dart:math';

import '../../../runs/strategy.dart';
import '../../system/foundations/scene/scene_box.dart';
import '../../system/foundations/scene/scene_controller.dart';
import '../../system/foundations/tokens/tokens.dart';
import '../strategy_series.dart';
import 'blocks.dart';
import 'file_cursor.dart';
import 'file_layout.dart';

/// The document as blocks, which split into finer ones on the way in.
class FileScene extends FileLayout {
  FileScene(super.document, super.cursor, this.strategy);

  final Strategy strategy;

  static const _floor = 0.3;
  static const _mostBytes = 36;

  List<int> get _bytes =>
      utf8.encode(document[value].text).take(_mostBytes).toList();

  static int _columnsFor(int bytes) => sqrt(bytes).ceil().clamp(3, 6);

  List<SceneBox> boxes() => switch (cursor.level) {
    FileLevel.file => _fileBoxes(),
    FileLevel.part => _partBoxes(),
    FileLevel.value => _valueBoxes(),
    FileLevel.bytes => _byteBoxes(),
  };

  SceneBox _plate(double width, double depth) => SceneBox(
    x: FileLayout.centerX,
    y: 0,
    z: 0,
    width: width,
    height: _floor,
    depth: depth,
    color: Tone.sheet.color,
  );

  SceneBox _block(
    int index, {
    required double x,
    required double z,
    required double width,
    required double depth,
    required FileTarget tag,
    double stretch = 1,
    double y = _floor,
    int tier = 1,
    int on = 0,
  }) {
    final value = document[index];
    return SceneBox(
      x: x,
      y: y,
      z: z,
      width: width,
      height: valueHeight(value, rate: 0.032) * stretch,
      depth: depth,
      color: valueColor(strategy.tone.color, value.kind),
      tier: tier,
      on: on,
      tag: tag,
    );
  }

  List<SceneBox> _fileBoxes() {
    final boxes = [_plate(7.5, 9.9)];
    for (var part = 0; part < FileLayout.parts; part++) {
      final (x, z) = partCenter(part);
      final plate = boxes.length;
      boxes.add(
        SceneBox(
          x: x,
          y: _floor,
          z: z,
          width: 3.46,
          height: 0.06,
          depth: 1.74,
          color: mix(Tone.sheet.color, Tone.ink.color, 0.06),
          tier: 1,
          on: 0,
          tag: PartTarget(part),
        ),
      );
      final length = startOf(part + 1) - startOf(part);
      final count = min(FileLayout.partBlocks, length);
      for (var i = 0; i < count; i++) {
        boxes.add(
          _block(
            startOf(part) + i * length ~/ count,
            x: x - 1.52 + i % 10 * 0.338,
            y: _floor + 0.06,
            z: z - 0.64 + i ~/ 10 * 0.32,
            width: 0.29,
            depth: 0.27,
            tier: 2,
            on: plate,
            tag: PartTarget(part),
          ),
        );
      }
    }
    return boxes;
  }

  List<SceneBox> _partBoxes() => [
    _plate(7.5, 9.9),
    for (var i = 0; i < blocks; i++)
      _block(
        valueOfBlock(i),
        x: blockCenter(i).$1,
        z: blockCenter(i).$2,
        width: 0.53,
        depth: 0.53,
        stretch: 1.4,
        tag: BlockTarget(i),
      ),
  ];

  double _valueStretch(int index) => index == value ? 2.4 : 1.5;

  List<SceneBox> _valueBoxes() => [
    _plate(7.5, 9.9),
    for (var i = 0; i < shown; i++)
      _block(
        firstShown + i,
        x: valueCenter(i).$1,
        z: valueCenter(i).$2,
        width: 1.68,
        depth: 1.08,
        stretch: _valueStretch(firstShown + i),
        tag: ValueTarget(firstShown + i),
      ),
  ];

  Iterable<({int byte, double x, double z, double height})>
  _bytePlaces() sync* {
    final bytes = _bytes;
    final columns = _columnsFor(bytes.length);
    final rows = (bytes.length / columns).ceil();
    for (final (index, byte) in bytes.indexed) {
      yield (
        byte: byte,
        x: FileLayout.centerX + (index % columns - (columns - 1) / 2) * 1.5,
        z: (index ~/ columns - (rows - 1) / 2) * 1.5,
        height: 0.5 + byte / 255 * 1.2,
      );
    }
  }

  List<SceneBox> _byteBoxes() {
    final count = _bytes.length;
    final columns = _columnsFor(count);
    final rows = (count / columns).ceil();
    return [
      _plate(columns * 1.5 + 0.4, rows * 1.5 + 0.4),
      for (final place in _bytePlaces())
        SceneBox(
          x: place.x,
          y: _floor,
          z: place.z,
          width: 1.36,
          height: place.height,
          depth: 1.36,
          color: valueColor(strategy.tone.color, document[value].kind),
          tier: 1,
          on: 0,
        ),
    ];
  }

  List<SceneTag> tags() => switch (cursor.level) {
    FileLevel.file => [
      SceneTag(
        x: partCenter(cursor.part).$1,
        y: 1.1,
        z: partCenter(cursor.part).$2,
        text: 'Part ${cursor.part + 1}',
        look: SceneTagLook.chip,
      ),
    ],
    FileLevel.part => const [],
    FileLevel.value => [
      for (var i = 0; i < shown; i++)
        SceneTag(
          x: valueCenter(i).$1,
          y:
              _floor +
              valueHeight(document[firstShown + i], rate: 0.032) *
                  _valueStretch(firstShown + i),
          z: valueCenter(i).$2,
          text: _shorten(document[firstShown + i].text.replaceAll('"', '')),
          look: SceneTagLook.mark,
        ),
    ],
    FileLevel.bytes => [
      for (final place in _bytePlaces()) ...[
        if (place.byte > 0x20 && place.byte < 0x7f)
          SceneTag(
            x: place.x,
            y: _floor + place.height,
            z: place.z - 0.15,
            text: String.fromCharCode(place.byte),
            look: SceneTagLook.glyph,
          ),
        SceneTag(
          x: place.x,
          y: _floor + place.height,
          z: place.z + 0.42,
          text: place.byte.toRadixString(16).toUpperCase().padLeft(2, '0'),
          look: SceneTagLook.mark,
        ),
      ],
    ],
  };

  static String _shorten(String text) {
    final letters = text.runes;
    return letters.length <= 9
        ? text
        : '${String.fromCharCodes(letters.take(8))}…';
  }

  /// Where the boxes of the present level come from, when they replace those
  /// of [before].
  SceneOrigin Function(SceneBox box) originFrom(FileLevel before) {
    if (before.index > cursor.level.index) {
      return (box) => (
        x: FileLayout.centerX + (box.x - FileLayout.centerX) * 1.8,
        y: box.y,
        z: box.z * 1.8,
        scale: 0.4,
      );
    }
    final (:x, :z, :scale) = _opened(before);
    return (box) => (
      x: x + (box.x - FileLayout.centerX) * scale,
      y: 0.5,
      z: z + box.z * scale,
      scale: scale,
    );
  }

  /// The place of the block that the level after [level] opens.
  ({double x, double z, double scale}) _opened(FileLevel level) {
    final ((x, z), scale) = switch (level) {
      FileLevel.file => (partCenter(cursor.part), 0.32),
      FileLevel.part => (blockCenter(min(cursor.block, blocks - 1)), 0.08),
      _ => (valueCenter(value - firstShown), 0.2),
    };
    return (x: x, z: z, scale: scale);
  }

  /// The camera moves towards the block that would open next.
  ({double x, double z, double distance}) get view {
    final level = cursor.level;
    final towards = cursor.place - level.index;
    final share = (towards * 1.2).clamp(0.0, 0.6);
    final distance = switch (level) {
      FileLevel.bytes => 34.4,
      FileLevel.value => 39.2,
      _ => 40.0,
    };
    final (:x, :z, scale: _) = level == FileLevel.bytes
        ? (x: FileLayout.centerX, z: 0.0, scale: 1.0)
        : _opened(level);
    return (
      x: FileLayout.centerX + (x - FileLayout.centerX) * share,
      z: z * share,
      distance: distance * (1 - towards * 0.5),
    );
  }
}
