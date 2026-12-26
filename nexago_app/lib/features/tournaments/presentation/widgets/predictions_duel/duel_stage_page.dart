import 'package:flutter/material.dart';

import '../../../domain/predictions/duel/prediction_duel_view.dart';
import '../predictions_ranking/ranking_metrics.dart';
import '../predictions_ranking/ranking_palette.dart';
import '../predictions_ranking/ranking_row_parts.dart';
import 'duel_court.dart';
import 'duel_metrics.dart';
import 'duel_palette.dart';

/// Um jogo no pager: a legenda em duas linhas e a quadra embaixo.
class DuelStagePage extends StatelessWidget {
  const DuelStagePage({
    super.key,
    required this.game,
    required this.sport,
    required this.metrics,
    required this.showHint,
    required this.onPick,
    required this.onLockedTap,
  });

  final PredictionDuelGame game;
  final String sport;
  final DuelStageMetrics metrics;
  final bool showHint;
  final ValueChanged<PredictionDuelSide> onPick;
  final VoidCallback onLockedTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    // Sem a segunda linha à vista, o rótulo falado leva o lugar.
    label: metrics.density.where == null
        ? '${game.semanticLabel}, ${game.whereLabel}'
        : game.semanticLabel,
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: RankingMetrics.maxContentWidth,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: metrics.legendHeight, child: _legend()),
            SizedBox(height: metrics.density.legendGap),
            SizedBox(
              height: metrics.courtHeight,
              child: DuelCourt(
                game: game,
                sport: sport,
                showHint: showHint,
                onPick: game.isLive ? null : onPick,
                onLockedTap: onLockedTap,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _legend() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: DuelStageMetrics.gutter),
    child: Column(
      children: [
        // Já está no rótulo da página.
        Flexible(
          child: ExcludeSemantics(
            child: _line(
              game.phaseLabel,
              metrics.density.phase,
              FontWeight.w700,
              game.isFinal ? DuelPalette.finalInk : RankingPalette.ink,
            ),
          ),
        ),
        if (metrics.density.where case final where?)
          Flexible(
            child: _line(
              game.whereLabel,
              where,
              FontWeight.w500,
              RankingPalette.softInk,
            ),
          ),
      ],
    ),
  );

  Widget _line(
    String text,
    DuelLegendLine line,
    FontWeight weight,
    Color color,
  ) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    textAlign: TextAlign.center,
    style: rankingRowText(
      size: line.size,
      line: line.line,
      weight: weight,
      color: color,
    ),
  );
}
