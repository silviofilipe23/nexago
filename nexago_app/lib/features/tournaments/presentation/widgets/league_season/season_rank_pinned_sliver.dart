import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Um item que rola com a lista e fica preso à borda quando sairia da tela:
/// ao pé enquanto está abaixo da área visível, ao topo quando já passou (o
/// `position: sticky` com `top` e `bottom` do CSS).
///
/// Precisa estar num [SeasonRankScrollView]: é ele que desenha este item por
/// cima dos vizinhos.
class SeasonRankPinnedSliver extends SingleChildRenderObjectWidget {
  const SeasonRankPinnedSliver({
    super.key,
    required this.isSticky,
    required Widget super.child,
  });

  /// Falso com a linha aberta: ela rola como as outras.
  final bool isSticky;

  @override
  RenderSeasonRankPinnedSliver createRenderObject(BuildContext context) =>
      RenderSeasonRankPinnedSliver(isSticky: isSticky);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderSeasonRankPinnedSliver renderObject,
  ) => renderObject.isSticky = isSticky;
}

class RenderSeasonRankPinnedSliver extends RenderSliverSingleBoxAdapter {
  RenderSeasonRankPinnedSliver({required bool isSticky}) : _isSticky = isSticky;

  bool _isSticky;
  set isSticky(bool value) {
    if (_isSticky == value) return;
    _isSticky = value;
    markNeedsLayout();
  }

  /// Altura que o item cobre no topo da lista, preso; 0 solto.
  double get pinnedTopExtent => _pinnedTop;
  double _pinnedTop = 0;

  /// Altura que o item cobre no pé da lista, preso; 0 solto.
  double get pinnedBottomExtent => _pinnedBottom;
  double _pinnedBottom = 0;

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      geometry = SliverGeometry.zero;
      return;
    }
    child.layout(constraints.asBoxConstraints(), parentUsesSize: true);
    final extent = child.size.height;
    final remaining = constraints.remainingPaintExtent;
    final painted = calculatePaintOffset(constraints, from: 0, to: extent);
    _pinnedTop = _isSticky && constraints.scrollOffset > 0 ? extent : 0;
    _pinnedBottom =
        _isSticky && constraints.scrollOffset == 0 && remaining < extent
        ? extent
        : 0;

    geometry = SliverGeometry(
      scrollExtent: extent,
      // Preso ao pé, o item sobe o tanto que falta para caber.
      paintOrigin: _pinnedBottom > 0 ? remaining - extent : 0,
      paintExtent: _pinnedTop > 0 ? math.min(extent, remaining) : painted,
      layoutExtent: painted,
      maxPaintExtent: extent,
      hitTestExtent: isPinned ? extent : painted,
      cacheExtent: calculateCacheOffset(constraints, from: 0, to: extent),
      visible: isPinned || painted > 0,
      hasVisualOverflow: extent > remaining || constraints.scrollOffset > 0,
    );
    setChildParentData(child, constraints, geometry!);
  }

  bool get isPinned => _pinnedTop > 0 || _pinnedBottom > 0;

  @override
  void setChildParentData(
    RenderObject child,
    SliverConstraints constraints,
    SliverGeometry geometry,
  ) {
    final data = child.parentData! as SliverPhysicalParentData;
    data.paintOffset = Offset(0, _childOffset);
  }

  double get _childOffset => isPinned ? 0 : -constraints.scrollOffset;

  @override
  double childMainAxisPosition(RenderBox child) => _childOffset;
}

/// [CustomScrollView] que desenha o [SeasonRankPinnedSliver] por cima dos
/// outros e entrega a ele o toque primeiro.
class SeasonRankScrollView extends CustomScrollView {
  const SeasonRankScrollView({
    super.key,
    super.controller,
    super.physics,
    super.slivers,
  });

  @override
  Widget buildViewport(
    BuildContext context,
    ViewportOffset offset,
    AxisDirection axisDirection,
    List<Widget> slivers,
  ) => _PinnedViewport(
    axisDirection: axisDirection,
    offset: offset,
    slivers: slivers,
    clipBehavior: clipBehavior,
  );
}

class _PinnedViewport extends Viewport {
  _PinnedViewport({
    super.axisDirection,
    required super.offset,
    super.slivers,
    super.clipBehavior,
  });

  @override
  RenderViewport createRenderObject(BuildContext context) =>
      _RenderPinnedViewport(
        axisDirection: axisDirection,
        crossAxisDirection: Viewport.getDefaultCrossAxisDirection(
          context,
          axisDirection,
        ),
        offset: offset,
        clipBehavior: clipBehavior,
      );
}

class _RenderPinnedViewport extends RenderViewport {
  _RenderPinnedViewport({
    super.axisDirection,
    required super.crossAxisDirection,
    required super.offset,
    super.clipBehavior,
  });

  @override
  Iterable<RenderSliver> get childrenInPaintOrder {
    final children = super.childrenInPaintOrder;
    return children
        .where((sliver) => sliver is! RenderSeasonRankPinnedSliver)
        .followedBy(children.whereType<RenderSeasonRankPinnedSliver>());
  }

  @override
  Iterable<RenderSliver> get childrenInHitTestOrder =>
      childrenInPaintOrder.toList().reversed;
}
