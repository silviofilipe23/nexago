import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/prize_draw_labels.dart';
import 'prize_draw_atoms.dart';

/// "Você está em N brindes" + o número da sorte que aparece no telão.
class LuckyNumberCard extends StatelessWidget {
  const LuckyNumberCard({
    super.key,
    required this.luckyNumber,
    required this.prizeCount,
  });

  final int luckyNumber;
  final int prizeCount;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return PrizeCard(
      highlight: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.check_circle_rounded, size: 18, color: colors.win),
              const SizedBox(width: 6),
              Text(
                youAreInLabel(prizeCount),
                style: AppTypography.soraRegular(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: colors.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const PrizeSectionLabel('Seu número da sorte'),
          Text(
            formatLuckyNumber(luckyNumber),
            key: const Key('prize-lucky-number'),
            style: AppTypography.mono(
              fontSize: 44,
              fontWeight: FontWeight.w700,
              letterSpacing: 3.5,
              color: colors.brandText,
            ),
          ),
          Text(
            'É ele que aparece no telão. Avisamos por notificação quando o '
            'sorteio começar.',
            style: AppTypography.bodyS.copyWith(
              color: colors.onSurfaceMuted,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
