import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/discovery_spotlight_models.dart';
import '../../../domain/tournament_poster_models.dart';
import '../discovery_spotlight/spotlight_row_tile.dart'
    show spotlightToneBarColor;
import '../discovery_spotlight/spotlight_steps_bar.dart';

/// Vagas da categoria: um ponto por vaga (até [maxDots]) ou a barra fina, e
/// embaixo quantas restam. Usado também na folha.
class PosterCategorySpots extends StatelessWidget {
  const PosterCategorySpots({
    super.key,
    required this.category,
    required this.ink,
  });

  static const int maxDots = 24;

  final PosterCategory category;
  final Color ink;

  Widget _meter(BuildContext context) {
    final total = category.total;
    final tone = spotlightToneBarColor(
      context,
      category.isDimmed ? SpotlightTone.muted : category.spotsTone,
    );
    if (total > maxDots) {
      return SpotlightFillBar(fill: category.enrolled / total, color: tone);
    }
    return _SpotDots(total: total, filled: category.enrolled, color: tone);
  }

  @override
  Widget build(BuildContext context) {
    final counter = category.spotsCounter;
    final isLow =
        !category.isDimmed && category.spotsTone == SpotlightTone.pending;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (category.total > 0) ...[_meter(context), const SizedBox(height: 8)],
        Row(
          children: [
            Expanded(
              child: Text(
                category.spotsLabel,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.soraRegular(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isLow ? context.themeColors.pending : ink,
                  height: 20 / 13,
                ),
              ),
            ),
            if (counter != null) ...[
              const SizedBox(width: 12),
              Text(
                counter,
                style: AppTypography.mono(
                  fontSize: 13,
                  color: ink,
                  height: 20 / 13,
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _SpotDots extends StatelessWidget {
  const _SpotDots({
    required this.total,
    required this.filled,
    required this.color,
  });

  static const double _height = 6;
  static const double _gap = 3;

  final int total;
  final int filled;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final empty = context.themeColors.onSurface.withValues(alpha: 0.14);
    return Row(
      children: [
        for (var i = 0; i < total; i++) ...[
          if (i > 0) const SizedBox(width: _gap),
          Expanded(
            child: Container(
              height: _height,
              decoration: BoxDecoration(
                color: i < filled ? color : empty,
                borderRadius: AppRadii.pillAll,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
