import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// O fundo fixo da rolagem: ocupa [extent] na lista, mas o [child] não sai do
/// lugar — o que vem depois sobe por cima dele. No repique do iOS o conteúdo
/// desce e o palco também fica.
///
/// Só cobre o palco quem for pintado depois: a `CustomScrollView` precisa de
/// `paintOrder: SliverPaintOrder.lastIsTop`.
class SliverRankingBackdrop extends SingleChildRenderObjectWidget {
  const SliverRankingBackdrop({
    super.key,
    required this.extent,
    required this.childHeight,
    required super.child,
  });

  /// Quanto rola até o conteúdo encostar no topo.
  final double extent;

  /// Altura do palco; pode passar de [extent] (a folha pousa sobre ele).
  final double childHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSliverRankingBackdrop(extent, childHeight);

  @override
  void updateRenderObject(
    BuildContext context,
    // ignore: library_private_types_in_public_api
    _RenderSliverRankingBackdrop renderObject,
  ) {
    renderObject
      ..extent = extent
      ..childHeight = childHeight;
  }
}

class _RenderSliverRankingBackdrop extends RenderSliverSingleBoxAdapter {
  _RenderSliverRankingBackdrop(this._extent, this._childHeight);

  double _extent;
  set extent(double value) {
    if (_extent == value) return;
    _extent = value;
    markNeedsLayout();
  }

  double _childHeight;
  set childHeight(double value) {
    if (_childHeight == value) return;
    _childHeight = value;
    markNeedsLayout();
  }

  /// Puxado além do topo, `overlap` traz (negativo) o quanto o conteúdo
  /// desceu: descontado, o palco fica parado.
  double get _childOffset => math.min(0, constraints.overlap);

  @override
  double childMainAxisPosition(RenderBox child) => _childOffset;

  @override
  void performLayout() {
    child!.layout(
      constraints.asBoxConstraints(
        minExtent: _childHeight,
        maxExtent: _childHeight,
      ),
    );
    geometry = SliverGeometry(
      scrollExtent: _extent,
      paintExtent: calculatePaintOffset(constraints, from: 0, to: _extent),
      maxPaintExtent: _extent,
      cacheExtent: calculateCacheOffset(constraints, from: 0, to: _extent),
      hasVisualOverflow: true,
    );
    (child!.parentData! as SliverPhysicalParentData).paintOffset =
        Offset(0, _childOffset);
  }
}
