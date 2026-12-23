import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import 'podium_stage.dart';

/// A rolagem sob o palco: um cabeçalho preso VAZIO guarda o lugar dele (o
/// palco é desenhado por cima, ver `PodiumStageGestures`), depois a faixa e o
/// painel, e o respiro da barra do polegar.
class PodiumScrollView extends StatelessWidget {
  const PodiumScrollView({
    super.key,
    required this.controller,
    required this.stageExtent,
    required this.topInset,
    required this.dockHeight,
    required this.heldOffset,
    required this.child,
  });

  final ScrollController controller;

  /// Altura do palco inteiro, sem a área segura.
  final Animation<double> stageExtent;
  final double topInset;
  final double dockHeight;

  /// Rolagem que precisa continuar possível: ao passar para um degrau de
  /// painel mais curto a tela não pode voltar sozinha. Zero = nada a segurar.
  final double heldOffset;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      controller: controller,
      slivers: [
        AnimatedBuilder(
          animation: stageExtent,
          builder: (_, __) => SliverPersistentHeader(
            pinned: true,
            delegate: _StageReserve(
              maxExtent: stageExtent.value + topInset,
              minExtent: PodiumStage.collapsedHeight + topInset,
            ),
          ),
        ),
        SliverNexaContentWidth(sliver: SliverToBoxAdapter(child: child)),
        SliverLayoutBuilder(
          builder: (_, constraints) => SliverToBoxAdapter(
            child: SizedBox(
              height: math.max(
                dockHeight,
                heldOffset > 0
                    ? constraints.viewportMainAxisExtent +
                          heldOffset -
                          constraints.precedingScrollExtent
                    : 0,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _StageReserve extends SliverPersistentHeaderDelegate {
  const _StageReserve({required this.maxExtent, required this.minExtent});

  @override
  final double maxExtent;

  @override
  final double minExtent;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) =>
      const SizedBox.expand();

  @override
  bool shouldRebuild(_StageReserve old) =>
      old.maxExtent != maxExtent || old.minExtent != minExtent;
}
