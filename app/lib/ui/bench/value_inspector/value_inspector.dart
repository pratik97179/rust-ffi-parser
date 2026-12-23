import 'package:flutter/widgets.dart';

import '../../../runs/document.dart';
import '../../system/compositions/section/section.dart';
import '../scenes/file_cursor.dart';
import '../scenes/file_layout.dart';
import '../wording.dart';

/// Names what the file scene shows. It is always equally tall, so the sheet
/// stays still while a person moves through the file.
class ValueInspector extends StatelessWidget {
  const ValueInspector({
    super.key,
    required this.document,
    required this.cursor,
    required this.child,
  });

  final Document document;
  final FileCursor cursor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final layout = FileLayout(document, cursor);
    final (title, aside) = switch (cursor.level) {
      FileLevel.file => (
        'Whole file',
        '${writeCount(document.length)} values, ${_blocks(layout)}',
      ),
      FileLevel.part => (
        'Part ${cursor.part + 1} of ${FileLayout.parts}',
        '${writeCount(layout.partLength)} values, ${_blocks(layout)}',
      ),
      _ => (_short(document[layout.value].text), document[layout.value].path),
    };
    return Section(
      title: title,
      aside: aside,
      note: cursor.level == FileLevel.file
          ? 'Time until the whole file is ready.'
          : 'No value can be used before the whole file is ready.',
      child: child,
    );
  }

  static String _blocks(FileLayout layout) => layout.valuesPerBlock == 1
      ? 'one in each block'
      : '${layout.valuesPerBlock} in each block';

  static String _short(String text) =>
      text.length <= 22 ? text : '${text.characters.take(21)}…';
}
