import 'package:flutter/widgets.dart';

import '../../foundations/tokens/tokens.dart';
import '../role_text/role_text.dart';

enum MeterSize { thin, regular }

/// A bar that fills by a share between 0 and 1.
class Meter extends StatelessWidget {
  const Meter({
    super.key,
    required this.share,
    required this.tone,
    this.size = MeterSize.regular,
    this.caption,
  });

  final double share;
  final Tone tone;
  final MeterSize size;

  /// Written on the bar. Only the regular size has room for it.
  final String? caption;

  static const _paleOpacity = 0.5;

  @override
  Widget build(BuildContext context) {
    final isThin = size == MeterSize.thin;
    final caption = isThin ? null : this.caption;
    return ClipRRect(
      borderRadius: BorderRadius.circular(Round.mark.pixels),
      child: ColoredBox(
        color: Tone.well.color,
        child: Stack(
          children: [
            Positioned.fill(
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: share.clamp(0, 1),
                // Text on the bar needs a paler color behind it.
                child: ColoredBox(
                  color: tone.color.withValues(
                    alpha: caption == null ? 1 : _paleOpacity,
                  ),
                ),
              ),
            ),
            // Gives the bar its size. The text can make it taller.
            Container(
              constraints: BoxConstraints(
                minHeight: (isThin ? Extent.meterThin : Extent.meter).pixels,
                minWidth: double.infinity,
              ),
              padding: EdgeInsets.only(left: Space.near.pixels),
              child: caption == null
                  ? null
                  : RoleText(caption, role: TextRole.tag, lines: 1),
            ),
          ],
        ),
      ),
    );
  }
}
