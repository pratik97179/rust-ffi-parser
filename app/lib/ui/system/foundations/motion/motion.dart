import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

import '../tokens/tokens.dart';

extension SpringMotion on Spring {
  SpringDescription get description => SpringDescription.withDurationAndBounce(
    duration: Duration(milliseconds: milliseconds),
    bounce: bounce,
  );
}

/// Whether the person asked for less motion. State then changes at once.
bool isCalm(BuildContext context) => MediaQuery.disableAnimationsOf(context);

/// Moves [controller] to [target] like a spring that keeps its present speed.
///
/// The controller must be unbounded, because a spring can pass its target.
void springTo(
  AnimationController controller,
  double target, {
  required Spring spring,
  required bool calm,
  double? velocity,
}) {
  if (calm) {
    controller.value = target;
    return;
  }
  controller.animateWith(
    SpringSimulation(
      spring.description,
      controller.value,
      target,
      velocity ?? controller.velocity,
      snapToEnd: true,
    ),
  );
}
