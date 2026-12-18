import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';

/// Peças da Início nova: cards sem borda, cantos mais redondos e cor por
/// função (o tom pinta o ícone, não a moldura).

/// Raio dos cards da Início.
const double kAthleteHomeCardRadius = 22;

/// Título de seção da Início ("Pra resolver 6", "Torneios e ligas · Ver tudo").
/// O título e o contador são Sora; o link usa a fonte do sistema.
class AthleteHomeSectionTitle extends StatelessWidget {
  const AthleteHomeSectionTitle({
    super.key,
    required this.title,
    this.count,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final int? count;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Row(
      children: [
        Flexible(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: colors.onSurface,
              letterSpacing: -0.2,
            ),
          ),
        ),
        if (count != null && count! > 0) ...[
          const SizedBox(width: 8),
          Container(
            key: const Key('athlete-home-section-count'),
            height: 20,
            padding: const EdgeInsets.symmetric(horizontal: 7),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.brand.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count',
              style: AppTypography.soraRegular(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: colors.brandText,
                height: 1,
              ),
            ),
          ),
        ],
        const Spacer(),
        if (actionLabel != null && onAction != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              foregroundColor: colors.brandText,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              minimumSize: const Size(44, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              actionLabel!,
              style: AppTypography.ui(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }
}

/// Ícone sobre um quadrado arredondado no tom da função.
class AthleteHomeToneIcon extends StatelessWidget {
  const AthleteHomeToneIcon({
    super.key,
    required this.icon,
    required this.tone,
    this.size = 40,
  });

  final IconData icon;

  /// Tom cru do [AppColors]; o desenho usa a versão legível do tema.
  final Color tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(size * 0.33),
      ),
      child: Icon(
        icon,
        size: size * 0.5,
        color: context.themeColors.readableTone(tone),
      ),
    );
  }
}
