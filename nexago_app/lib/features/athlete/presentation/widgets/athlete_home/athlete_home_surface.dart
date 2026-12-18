import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';

/// Peças da Início nova: cards sem borda, cantos mais redondos e cor por
/// função (o tom pinta o ícone, não a moldura).

/// Raio dos cards da Início.
const double kAthleteHomeCardRadius = 22;

/// Título de seção da Início ("Pra resolver 6", "Torneios e ligas · Ver tudo").
/// Título e link na fonte do sistema; o contador em Sora.
class AthleteHomeSectionTitle extends StatelessWidget {
  const AthleteHomeSectionTitle({
    super.key,
    required this.title,
    this.count,
    this.accent,
    this.live = false,
    this.actionLabel,
    this.onAction,
    this.note,
  });

  final String title;

  /// Nota cinza à direita, no lugar do link ("últimos 12 meses").
  final String? note;
  final int? count;

  /// Texto curto ao lado do título, no tom da marca ("1 de 6").
  final String? accent;

  /// Ponto vermelho ao lado do título: tem coisa ao vivo na seção.
  final bool live;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    // O título encolhe antes do contador e do "1 de 6"; o link fica na direita.
    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.ui(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                    height: 24 / 18,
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
              if (live) ...[
                const SizedBox(width: 8),
                Container(
                  key: const Key('athlete-home-section-live'),
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: colors.live,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: colors.live.withValues(alpha: 0.2),
                        spreadRadius: 4,
                      ),
                    ],
                  ),
                ),
              ],
              if (accent != null) ...[
                const SizedBox(width: 8),
                Text(
                  accent!,
                  style: AppTypography.ui(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: colors.brandText,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (note != null)
          Text(
            note!,
            style: AppTypography.ui(
              fontSize: 13,
              color: colors.onSurfaceMuted,
            ),
          ),
        if (actionLabel != null && onAction != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              foregroundColor: colors.brandText,
              padding: EdgeInsets.zero,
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
