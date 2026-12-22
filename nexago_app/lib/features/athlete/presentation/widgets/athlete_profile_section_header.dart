import 'package:flutter/material.dart';

import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';

/// Cabeçalho de seção reutilizado no perfil do atleta.
///
/// [trailing]/[onTrailingTap] são opcionais: quando ausentes, mostra só o
/// título (ex.: "Joga com", sem ação "ver tudo"). A altura mínima é a do alvo
/// de toque, com ou sem ação, e já serve de respiro até o conteúdo.
class AthleteProfileSectionHeader extends StatelessWidget {
  const AthleteProfileSectionHeader({
    super.key,
    required this.title,
    this.trailing,
    this.onTrailingTap,
    this.trailingBrand = false,
  });

  static const double _minHeight = 44;

  final String title;
  final String? trailing;
  final VoidCallback? onTrailingTap;
  final bool trailingBrand;

  @override
  Widget build(BuildContext context) {
    final trailingLabel = trailing;
    final onTap = onTrailingTap;

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _minHeight),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.soraRegular(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                  color: context.themeColors.onSurface,
                ),
              ),
            ),
          ),
          if (trailingLabel != null && onTap != null)
            _trailingButton(context, trailingLabel, onTap),
        ],
      ),
    );
  }

  Widget _trailingButton(
    BuildContext context,
    String label,
    VoidCallback onTap,
  ) {
    final color = trailingBrand
        ? context.themeColors.brandText
        : context.themeColors.onSurfaceMuted;
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: color,
        padding: EdgeInsets.zero,
        minimumSize: const Size.square(_minHeight),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: AppTypography.soraRegular(
              fontSize: 11,
              letterSpacing: 0.8,
              color: color,
            ),
          ),
          const SizedBox(width: 2),
          Icon(Icons.chevron_right_rounded, size: 18, color: color),
        ],
      ),
    );
  }
}
