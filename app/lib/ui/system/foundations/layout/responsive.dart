import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../tokens/tokens.dart';

/// Whether the content belongs beside the scene instead of over it.
bool isWide(Size size) =>
    size.width >= Extent.wide.pixels || size.width > size.height;

/// Above this scale, text no longer fits into drawings, bars and columns.
const _largestDrawingScale = 1.3;

/// Whether things that normally stand side by side need a line each.
bool isLargeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(1) > _largestDrawingScale;

/// The person's text size, for text that is painted into a drawing.
TextScaler drawingScaler(BuildContext context) =>
    MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: _largestDrawingScale);

extension ScaledExtent on Extent {
  /// A size that has to hold text grows with that text.
  double scaled(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(pixels);
}

/// Reports the size of its child when that changes.
class Measured extends SingleChildRenderObjectWidget {
  const Measured({super.key, required this.onSize, super.child});

  /// Called during layout, so changes have to wait for the next frame.
  final ValueChanged<Size> onSize;

  @override
  RenderObject createRenderObject(BuildContext context) => _MeasuredBox(onSize);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _MeasuredBox).onSize = onSize;
}

class _MeasuredBox extends RenderProxyBox {
  _MeasuredBox(this.onSize);

  ValueChanged<Size> onSize;
  Size? _reported;

  @override
  void performLayout() {
    super.performLayout();
    if (size == _reported) return;
    _reported = size;
    onSize(size);
  }
}
