import 'package:flutter/material.dart';

/// Um bloco com título que fica preso no alto da rolagem enquanto o bloco
/// passa por baixo dele.
///
/// A folha tem uma rolagem só, de caixa, em que `SliverPersistentHeader` não
/// entra. O título é repintado no lugar certo a cada quadro, sem layout.
class PublicProfileStickyHeader extends StatelessWidget {
  const PublicProfileStickyHeader({
    super.key,
    required this.headerHeight,
    required this.header,
    required this.child,
  });

  final double headerHeight;
  final Widget header;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          Padding(
            padding: EdgeInsets.only(top: headerHeight),
            child: child,
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: Builder(
                builder: (blockContext) => Flow(
                  delegate: _StickyDelegate(
                    scrollable: Scrollable.maybeOf(context),
                    block: blockContext,
                    height: headerHeight,
                  ),
                  children: [header],
                ),
              ),
            ),
          ),
        ],
      );
}

class _StickyDelegate extends FlowDelegate {
  _StickyDelegate({
    required this.scrollable,
    required this.block,
    required this.height,
  }) : super(repaint: scrollable?.position);

  final ScrollableState? scrollable;
  final BuildContext block;
  final double height;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      BoxConstraints.tightFor(width: constraints.maxWidth, height: height);

  @override
  void paintChildren(FlowPaintingContext context) {
    final box = block.findRenderObject() as RenderBox?;
    final viewport = scrollable?.context.findRenderObject();
    final top = box == null || viewport == null
        ? 0.0
        : box.localToGlobal(Offset.zero, ancestor: viewport).dy;
    final travel = (context.size.height - height).clamp(0.0, double.infinity);
    context.paintChild(
      0,
      transform:
          Matrix4.translationValues(0, (-top).clamp(0.0, travel).toDouble(), 0),
    );
  }

  @override
  bool shouldRepaint(_StickyDelegate oldDelegate) =>
      oldDelegate.scrollable != scrollable ||
      oldDelegate.block != block ||
      oldDelegate.height != height;
}
