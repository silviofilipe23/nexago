import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/podium/tournament_podium_view.dart';
import '../tournament_poster/poster_atoms.dart';

/// Placar da final: quem venceu em destaque, parciais em colunas e o total.
class PodiumFinalScore extends StatelessWidget {
  const PodiumFinalScore({super.key, required this.score, this.onTap});

  /// As colunas têm largura fixa: acima disto os números não caberiam.
  static const double _maxTextScale = 1.3;

  final PodiumFinalScoreView score;

  /// Abre a partida. Nulo tira a seta e o toque.
  final VoidCallback? onTap;

  /// Parciais por linha: as duas usam a mesma conta para alinhar. Em jogo de
  /// set único a parcial é o próprio total, então a coluna não aparece.
  int get _columns {
    final count = math.max(
      score.winner.partials.length,
      score.loser.partials.length,
    );
    return count > 1 ? count : 0;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final block = MediaQuery.withClampedTextScaling(
      maxScaleFactor: _maxTextScale,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceRaised,
          borderRadius: AppRadii.lgAll,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _ScoreCaption(showsArrow: onTap != null),
              const SizedBox(height: AppSpacing.xs),
              _ScoreRow(side: score.winner, columns: _columns, isWinner: true),
              _ScoreRow(side: score.loser, columns: _columns, isWinner: false),
            ],
          ),
        ),
      ),
    );
    if (onTap == null) {
      return Semantics(
        label: score.semanticLabel,
        excludeSemantics: true,
        child: block,
      );
    }
    return PosterPressable(
      onTap: onTap,
      semanticLabel: score.semanticLabel,
      child: block,
    );
  }
}

class _ScoreCaption extends StatelessWidget {
  const _ScoreCaption({required this.showsArrow});

  static const double _arrowSize = 20;

  final bool showsArrow;

  @override
  Widget build(BuildContext context) {
    final muted = context.themeColors.onSurfaceMuted;
    return Row(
      children: [
        Expanded(
          child: Text(
            'Placar da final',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: muted,
              height: 18 / 13,
            ),
          ),
        ),
        if (showsArrow)
          Icon(Icons.chevron_right_rounded, size: _arrowSize, color: muted),
      ],
    );
  }
}

class _ScoreRow extends StatelessWidget {
  const _ScoreRow({
    required this.side,
    required this.columns,
    required this.isWinner,
  });

  static const double _minHeight = 30;
  static const double _partialWidth = 28;
  static const double _totalWidth = 34;

  final PodiumFinalSideView side;
  final int columns;
  final bool isWinner;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final ink = isWinner ? colors.onSurface : posterSecondary(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _minHeight),
      child: Row(
        children: [
          Expanded(
            child: Text(
              side.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.soraRegular(
                fontSize: 14,
                fontWeight: isWinner ? FontWeight.w700 : FontWeight.w500,
                color: ink,
                height: 20 / 14,
                letterSpacing: -0.2,
              ),
            ),
          ),
          for (var i = 0; i < columns; i++) _partialCell(colors, i),
          SizedBox(
            width: _totalWidth,
            child: Text(
              side.total,
              maxLines: 1,
              softWrap: false,
              textAlign: TextAlign.right,
              style: AppTypography.mono(
                fontSize: 21,
                color: ink,
                height: 26 / 21,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _partialCell(AppThemeColors colors, int index) {
    final partial = index < side.partials.length ? side.partials[index] : null;
    final won = partial?.won ?? false;
    return SizedBox(
      width: _partialWidth,
      child: Text(
        partial?.text ?? '',
        maxLines: 1,
        softWrap: false,
        textAlign: TextAlign.right,
        style: AppTypography.mono(
          fontSize: 14,
          fontWeight: won ? FontWeight.w700 : FontWeight.w500,
          color: won ? colors.onSurface : colors.onSurfaceMuted,
          height: 20 / 14,
        ),
      ),
    );
  }
}
