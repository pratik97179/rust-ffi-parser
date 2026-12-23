import 'package:flutter/widgets.dart';

import '../../foundations/layout/responsive.dart';
import '../../foundations/tokens/tokens.dart';
import '../../primitives/role_text/role_text.dart';

/// The frame of every block of content: a title, a short fact on the right,
/// and one thing below.
class Section extends StatelessWidget {
  const Section({
    super.key,
    required this.title,
    this.aside,
    this.note,
    this.child,
  });

  final String title;
  final String? aside;

  /// A sentence below the content.
  final String? note;

  final Widget? child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(vertical: Space.near.pixels),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.hug.pixels,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          spacing: Space.near.pixels,
          children: [
            Semantics(
              header: true,
              child: RoleText(title, role: TextRole.heading),
            ),
            if (aside case final aside?)
              Expanded(
                child: RoleText(
                  aside,
                  role: TextRole.note,
                  tone: Tone.inkSoft,
                  align: TextAlign.end,
                ),
              ),
          ],
        ),
        ?child,
        if (note case final note?)
          RoleText(note, role: TextRole.note, tone: Tone.inkSoft),
      ],
    ),
  );
}

/// Sections below each other, with a line between them.
class SectionList extends StatelessWidget {
  const SectionList({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (index, child) in children.indexed) ...[
        if (index > 0)
          ColoredBox(
            color: Tone.line.color,
            child: SizedBox(height: Extent.hairline.pixels),
          ),
        child,
      ],
    ],
  );
}

/// Two short sections side by side, or below each other when text is large.
class SectionPair extends StatelessWidget {
  const SectionPair({super.key, required this.first, required this.second});

  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) {
    if (isLargeText(context)) {
      return SectionList(children: [first, second]);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Space.block.pixels,
      children: [
        Expanded(child: first),
        Expanded(child: second),
      ],
    );
  }
}
