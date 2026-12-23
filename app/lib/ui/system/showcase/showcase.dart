import 'package:flutter/widgets.dart';

import '../foundations/tokens/tokens.dart';
import '../primitives/role_text/role_text.dart';

/// One entry of the gallery: what a widget is for, live examples, and the
/// tokens it reads.
class Showcase extends StatelessWidget {
  const Showcase({
    super.key,
    required this.name,
    required this.purpose,
    required this.tokens,
    required this.examples,
  });

  /// The name of the class.
  final String name;

  final String purpose;
  final List<String> tokens;

  /// Each example by what it shows, such as `Disabled`.
  final Map<String, Widget> examples;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(vertical: Space.edge.pixels),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.group.pixels,
      children: [
        RoleText(name, role: TextRole.measure),
        RoleText(purpose, role: TextRole.note, tone: Tone.inkSoft),
        for (final MapEntry(key: label, value: example) in examples.entries)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.hug.pixels,
            children: [
              RoleText(label, role: TextRole.mark, tone: Tone.inkSoft),
              Align(alignment: Alignment.centerLeft, child: example),
            ],
          ),
        RoleText(
          'Tokens: ${tokens.join(', ')}',
          role: TextRole.mark,
          tone: Tone.inkSoft,
        ),
      ],
    ),
  );
}

/// Keeps the state of an example that a person can change.
class Playable<T> extends StatefulWidget {
  const Playable(this.initial, this.builder, {super.key});

  final T initial;
  final Widget Function(T value, ValueChanged<T> onChanged) builder;

  @override
  State<Playable<T>> createState() => _PlayableState<T>();
}

class _PlayableState<T> extends State<Playable<T>> {
  late T _value = widget.initial;

  @override
  Widget build(BuildContext context) =>
      widget.builder(_value, (value) => setState(() => _value = value));
}
