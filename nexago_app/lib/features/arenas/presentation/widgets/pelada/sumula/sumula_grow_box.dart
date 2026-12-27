import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

enum SumulaGrowSlot { closed, open }

/// Linha fechada e súmula aberta uma sobre a outra; a altura vai de uma à
/// outra conforme [progress]. Só refaz o próprio layout a cada quadro: as duas
/// são medidas uma vez, na altura natural.
class SumulaGrowBox
    extends SlottedMultiChildRenderObjectWidget<SumulaGrowSlot, RenderBox> {
  const SumulaGrowBox({
    super.key,
    required this.progress,
    required this.closed,
    this.open,
  });

  final Animation<double> progress;
  final Widget closed;

  /// `null` enquanto a pelada nunca foi aberta.
  final Widget? open;

  @override
  Iterable<SumulaGrowSlot> get slots => SumulaGrowSlot.values;

  @override
  Widget? childForSlot(SumulaGrowSlot slot) => switch (slot) {
        SumulaGrowSlot.closed => closed,
        SumulaGrowSlot.open => open,
      };

  @override
  RenderSumulaGrowBox createRenderObject(BuildContext context) =>
      RenderSumulaGrowBox(progress);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderSumulaGrowBox renderObject,
  ) =>
      renderObject.progress = progress;
}

class RenderSumulaGrowBox extends RenderBox
    with SlottedContainerRenderObjectMixin<SumulaGrowSlot, RenderBox> {
  RenderSumulaGrowBox(this._progress);

  Animation<double> _progress;
  set progress(Animation<double> value) {
    if (_progress == value) return;
    if (attached) _progress.removeListener(markNeedsLayout);
    _progress = value;
    if (attached) _progress.addListener(markNeedsLayout);
    markNeedsLayout();
  }

  RenderBox get _closed => childForSlot(SumulaGrowSlot.closed)!;
  RenderBox? get _open => childForSlot(SumulaGrowSlot.open);

  @override
  Iterable<RenderBox> get children =>
      // O framework lê isto ainda sem os filhos montados.
      SumulaGrowSlot.values.map(childForSlot).nonNulls;

  /// Quanto a linha cresce ao abrir por inteiro.
  double get extra {
    final open = _open;
    return open == null ? 0 : open.size.height - _closed.size.height;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _progress.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _progress.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  void performLayout() {
    final inner = BoxConstraints.tightFor(width: constraints.maxWidth);
    for (final child in children) {
      child.layout(inner, parentUsesSize: true);
    }
    size = constraints.constrain(
      Size(
        constraints.maxWidth,
        math.max(0, _closed.size.height + extra * _progress.value),
      ),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_open case final open?) context.paintChild(open, offset);
    context.paintChild(_closed, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      (_open?.hitTest(result, position: position) ?? false) ||
      _closed.hitTest(result, position: position);
}
