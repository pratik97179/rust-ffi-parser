import 'package:flutter/widgets.dart';

import '../../../runs/quick_run.dart';
import '../../../runs/strategy.dart';
import '../../system/compositions/section/section.dart';
import '../../system/foundations/tokens/tokens.dart';
import '../../system/primitives/meter/meter.dart';

/// Compares the two fastest strategies with the smallest difference that
/// counts. It never says yes, because the noise of this phone is not known.
class GapVerdict extends StatelessWidget {
  const GapVerdict({super.key, required this.run});

  final QuickRun run;

  static const _needed = 0.1;
  static const _widest = 0.25;

  @override
  Widget build(BuildContext context) {
    final totals = Strategy.values.map(run.total).toList()..sort();
    final gap = 1 - totals[0] / totals[1];
    final percent = '${(gap * 100).round()}%';
    return Section(
      title: 'Is the gap real?',
      aside: gap < _needed ? 'Too small' : 'Maybe',
      note: gap < _needed
          ? 'Gap $percent. It needs 10% to count.'
          : 'Gap $percent. The noise of this phone is not measured yet.',
      child: Meter(share: gap / _widest, tone: Tone.accent),
    );
  }
}
