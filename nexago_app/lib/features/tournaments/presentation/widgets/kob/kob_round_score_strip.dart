import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_radii.dart';
import 'package:nexago_app/core/theme/app_spacing.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';

import '../../../domain/kob/kob_round_scores.dart';

const _tintAlpha = 0.14;

/// Os pontos do atleta em cada rodada: "R1 21 · R2 15 · R3 Folga". Quebra de
/// linha em vez de rolar para o lado, porque um grupo de 8 tem sete rodadas.
class KobRoundScoreStrip extends StatelessWidget {
  const KobRoundScoreStrip({super.key, required this.scores});

  final List<KobRoundScore> scores;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: [for (final score in scores) _ScoreChip(score: score)],
    );
  }
}

class _ScoreChip extends StatelessWidget {
  const _ScoreChip({required this.score});

  final KobRoundScore score;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final win = colors.win;
    final live = colors.live;
    final (text, border, fill) = switch (score.state) {
      KobRoundScoreState.won => (win, win, win.withValues(alpha: _tintAlpha)),
      KobRoundScoreState.lost => (colors.onSurface, colors.outline, null),
      KobRoundScoreState.live => (live, live, null),
      KobRoundScoreState.rest || KobRoundScoreState.pending => (
          colors.onSurfaceMuted,
          colors.outline,
          null
        ),
    };

    return Semantics(
      label: score.description,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: fill,
          border: Border.all(color: border),
          borderRadius: AppRadii.smAll,
        ),
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'R${score.round} ',
                style: TextStyle(
                  color: colors.onSurfaceMuted,
                  fontWeight: FontWeight.w500,
                ),
              ),
              TextSpan(text: score.label),
            ],
          ),
          style: AppTypography.monoMeta.copyWith(
            color: text,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}
