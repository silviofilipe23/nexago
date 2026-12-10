import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';

import '../../../../../core/theme/app_colors.dart';

/// Faixa de uma linha no topo do perfil (promoção, Clubinho): ícone, título,
/// destaque e detalhe, com seta. O título fica inteiro até [_titleShare] da
/// largura; o detalhe é que corta.
class ArenaDetailStrip extends StatelessWidget {
  const ArenaDetailStrip({
    super.key,
    required this.icon,
    required this.title,
    required this.accent,
    required this.accentColor,
    required this.detail,
    required this.semanticsLabel,
    required this.onTap,
    this.tinted = false,
  });

  /// Fração da largura que o título pode ocupar antes de cortar.
  static const double _titleShare = 0.5;

  final IconData icon;
  final String title;
  final String accent;
  final Color accentColor;
  final String detail;
  final String semanticsLabel;
  final VoidCallback onTap;

  /// Fundo laranja da marca (promoção); sem ele, o cartão neutro do tema.
  final bool tinted;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final theme = Theme.of(context);
    final background = tinted
        ? AppColors.brand.withValues(alpha: 0.10)
        : colors.surfaceCard;
    final border = tinted
        ? AppColors.brand.withValues(alpha: 0.32)
        : colors.outline.withValues(alpha: 0.35);

    return Semantics(
      button: true,
      label: semanticsLabel,
      excludeSemantics: true,
      child: Material(
        color: background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
            child: Row(
              children: [
                Icon(icon, size: 18, color: accentColor),
                const SizedBox(width: 8),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) => Row(
                      children: [
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: constraints.maxWidth * _titleShare,
                          ),
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: colors.onSurface,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          accent,
                          maxLines: 1,
                          style: AppTypography.mono(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: accentColor,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            detail,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: colors.onSurfaceMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: colors.onSurfaceMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
