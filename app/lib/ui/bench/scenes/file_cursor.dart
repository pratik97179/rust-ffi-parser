enum FileLevel {
  file('File'),
  part('Part'),
  value('Values'),
  bytes('Bytes');

  const FileLevel(this.label);

  final String label;
}

/// Where a person is inside a document. Going back to a coarser level keeps
/// the finer choices.
class FileCursor {
  const FileCursor({
    this.place = 0,
    this.part = 3,
    this.block = 40,
    this.value,
  });

  /// Follows the dial. The nearest level is shown.
  final double place;

  /// One of ten equal parts of the document.
  final int part;

  /// One of the blocks that a part is shown with.
  final int block;

  /// The chosen value, or null to take one from the block.
  final int? value;

  FileLevel get level => FileLevel.values[place.round()];

  FileCursor at(double place) =>
      FileCursor(place: place, part: part, block: block, value: value);
}

/// What a tapped block stands for.
sealed class FileTarget {}

class PartTarget extends FileTarget {
  PartTarget(this.part);
  final int part;
}

class BlockTarget extends FileTarget {
  BlockTarget(this.block);
  final int block;
}

class ValueTarget extends FileTarget {
  ValueTarget(this.value);
  final int value;
}
