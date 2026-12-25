import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:nexago_app/core/layout/nexa_content_width.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_sheet_mine.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_sheet_section.dart';

/// A rolagem única da tela. Começa por um cabeçalho preso VAZIO, que guarda o
/// lugar do palco e da cabeça da folha (desenhados por cima, fora da rolagem),
/// e segue com o que rola: o próximo jogo do atleta e os grupos.
class ScoreboardSheetScrollView extends StatelessWidget {
  const ScoreboardSheetScrollView({
    super.key,
    required this.controller,
    required this.physics,
    required this.view,
    required this.metrics,
    required this.endPadding,
    required this.onPutOnStage,
    required this.onOpenRow,
    required this.onToggleFollow,
  });

  final ScrollController controller;
  final ScrollPhysics physics;
  final CategoryScoreboardView view;
  final ScoreboardMetrics metrics;

  /// Folga depois da última linha, para ela ficar livre acima da doca.
  final double endPadding;

  /// Id da partida: bloco laranja e cartões do dia.
  final ValueChanged<String> onPutOnStage;
  final ValueChanged<ScoreboardRow> onOpenRow;
  final ValueChanged<String> onToggleFollow;

  @override
  Widget build(BuildContext context) {
    final myNext = view.myNext;
    return ScrollConfiguration(
      // O esticão do Android deformaria a lista e não a cabeça da folha.
      behavior: ScrollConfiguration.of(
        context,
      ).copyWith(overscroll: false, scrollbars: false),
      child: CustomScrollView(
        controller: controller,
        physics: physics,
        slivers: [
          SliverPersistentHeader(
            pinned: true,
            delegate: _StageReserve(
              maxExtent: metrics.low + ScoreboardMetrics.headHeight,
              minExtent: metrics.high + ScoreboardMetrics.headHeight,
            ),
          ),
          if (myNext != null)
            _box(
              ScoreboardMyNextBlock(
                next: myNext,
                onTap: () => onPutOnStage(myNext.matchId),
                onToggleFollow: () => onToggleFollow(myNext.matchId),
              ),
            ),
          if (view.myDay.isNotEmpty)
            _box(ScoreboardMyDayCards(cards: view.myDay, onTap: onPutOnStage)),
          for (final section in view.sections)
            SliverNexaContentWidth(
              key: ValueKey(section.id),
              sliver: ScoreboardSliverSection(
                section: section,
                onOpenRow: onOpenRow,
                onToggleFollow: onToggleFollow,
              ),
            ),
          _tail(),
        ],
      ),
    );
  }

  Widget _box(Widget child) =>
      SliverNexaContentWidth(sliver: SliverToBoxAdapter(child: child));

  /// Com poucos jogos, completa até o encaixe alto ser alcançável.
  Widget _tail() => SliverLayoutBuilder(
    builder: (_, constraints) => SliverToBoxAdapter(
      child: SizedBox(
        height: math.max(
          endPadding,
          constraints.viewportMainAxisExtent +
              metrics.highOffset -
              constraints.precedingScrollExtent,
        ),
      ),
    ),
  );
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
