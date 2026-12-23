import 'package:flutter/material.dart';

import '../compositions/choice_list/choice_list_showcase.dart';
import '../compositions/dial/dial_showcase.dart';
import '../compositions/dot_strip/dot_strip_showcase.dart';
import '../compositions/line_chart/line_chart_showcase.dart';
import '../compositions/meter_rows/meter_rows_showcase.dart';
import '../compositions/peek_sheet/peek_sheet_showcase.dart';
import '../compositions/scene_view/scene_view_showcase.dart';
import '../compositions/section/section_showcase.dart';
import '../compositions/stacked_bars/stacked_bars_showcase.dart';
import '../compositions/step_control/step_control_showcase.dart';
import '../compositions/tab_strip/tab_strip_showcase.dart';
import '../compositions/unit_grid/unit_grid_showcase.dart';
import '../compositions/value_table/value_table_showcase.dart';
import '../foundations/tokens/tokens.dart';
import '../primitives/action_button/action_button_showcase.dart';
import '../primitives/icon_action_button/icon_action_button_showcase.dart';
import '../primitives/key_badge/key_badge_showcase.dart';
import '../primitives/meter/meter_showcase.dart';
import '../primitives/role_text/role_text_showcase.dart';
import '../primitives/surface/surface_showcase.dart';
import '../primitives/role_text/role_text.dart';

/// Every widget of the design system, live.
class Gallery extends StatelessWidget {
  const Gallery({super.key});

  static final _groups = {
    'Primitives': [
      roleTextShowcase,
      surfaceShowcase,
      actionButtonShowcase,
      iconActionButtonShowcase,
      keyBadgeShowcase,
      meterShowcase,
    ],
    'Compositions': [
      sectionShowcase,
      peekSheetShowcase,
      tabStripShowcase,
      stepControlShowcase,
      dialShowcase,
      choiceListShowcase,
      valueTableShowcase,
      meterRowsShowcase,
      lineChartShowcase,
      dotStripShowcase,
      stackedBarsShowcase,
      unitGridShowcase,
      sceneViewShowcase,
    ],
  };

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Tone.sheet.color,
    body: SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(Space.edge.pixels),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final MapEntry(key: title, value: entries)
                in _groups.entries) ...[
              RoleText(title, role: TextRole.title),
              ...entries,
            ],
          ],
        ),
      ),
    ),
  );
}
