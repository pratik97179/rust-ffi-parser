import '../../foundations/tokens/tokens.dart';
import '../../showcase/showcase.dart';
import 'role_text.dart';

final roleTextShowcase = Showcase(
  name: 'RoleText',
  purpose:
      'The one way to show text. Its look comes from what the '
      'text is for.',
  tokens: const ['text.*', 'color.ink'],
  examples: {
    for (final role in TextRole.values)
      role.name: RoleText('Three ways', role: role),
    'Strong': const RoleText('Three ways', emphasis: TextEmphasis.strong),
  },
);
