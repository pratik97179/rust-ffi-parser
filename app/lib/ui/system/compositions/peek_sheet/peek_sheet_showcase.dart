import 'package:flutter/widgets.dart';

import '../../compositions/section/section.dart';
import '../../foundations/tokens/tokens.dart';
import '../../showcase/showcase.dart';
import 'peek_sheet.dart';

final peekSheetShowcase = Showcase(
  name: 'PeekSheet',
  purpose:
      'A sheet over a scene. Closed, it shows the first part of '
      'its content.',
  tokens: const ['round.sheet', 'color.sheet', 'color.handle', 'spring.liquid'],
  examples: {
    'Drag or tap the handle': SizedBox(
      height: 320,
      child: ClipRect(
        child: ColoredBox(
          color: Tone.room.color,
          child: PeekSheet(
            page: 'example',
            topGap: 40,
            bottomGap: 0,
            onRest: (_) {},
            child: const Column(
              children: [
                SheetLead(
                  child: Section(
                    title: 'Shown while closed',
                    note: 'The first part.',
                  ),
                ),
                Section(title: 'Shown when open', note: 'The rest.'),
              ],
            ),
          ),
        ),
      ),
    ),
  },
);
