import 'package:flutter/material.dart';

import '../../../domain/predictions/duel/prediction_duel_view.dart';
import '../predictions_ranking/ranking_palette.dart';
import '../predictions_ranking/ranking_row_parts.dart';
import 'duel_metrics.dart';

/// No lugar da quadra quando não há jogo aberto.
class DuelStageEmpty extends StatelessWidget {
  const DuelStageEmpty({super.key, required this.empty});

  static const double _maxTextWidth = 320;
  static const double _gap = 8;

  final PredictionDuelEmptyStage empty;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: DuelStageMetrics.gutter),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _maxTextWidth),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              header: true,
              child: Text(
                empty.title,
                textAlign: TextAlign.center,
                style: rankingRowText(
                  size: 22,
                  line: 28,
                  weight: FontWeight.w800,
                  letterSpacing: -0.7,
                ),
              ),
            ),
            const SizedBox(height: _gap),
            Text(
              empty.body,
              textAlign: TextAlign.center,
              style: rankingRowText(
                size: 15,
                line: 22,
                weight: FontWeight.w500,
                color: RankingPalette.softInk,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
