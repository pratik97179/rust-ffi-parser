import 'package:flutter/material.dart';

import '../../showcase/showcase.dart';
import 'icon_action_button.dart';

final iconActionButtonShowcase = Showcase(
  name: 'IconActionButton',
  purpose: 'A round button with a picture on it.',
  tokens: const ['color.well', 'size.control-compact', 'size.target'],
  examples: {
    'Regular': IconActionButton(Icons.add, label: 'More', onPressed: () {}),
    'Disabled': const IconActionButton(
      Icons.add,
      label: 'More',
      onPressed: null,
    ),
  },
);
