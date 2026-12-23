import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../tournament_poster/poster_atoms.dart';
import 'season_style.dart';

enum SeasonButtonLook {
  /// Laranja, tinta escura: a ação da etapa aberta.
  primary,

  /// Cheio na cor do texto.
  solid,

  /// Pílula cinza translúcida.
  neutral,
}

/// Botão em pílula do pé do cartão.
class SeasonButton extends StatelessWidget {
  const SeasonButton({
    super.key,
    required this.label,
    required this.look,
    required this.onTap,
    this.minHeight = 56,
    this.fontSize = 16,
  });

  final String label;
  final SeasonButtonLook look;
  final VoidCallback onTap;
  final double minHeight;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final (fill, ink) = switch (look) {
      SeasonButtonLook.primary => (AppColors.brand, AppColors.canvas),
      SeasonButtonLook.solid => (colors.onSurface, colors.canvas),
      SeasonButtonLook.neutral => (
        colors.onSurface.withValues(alpha: SeasonStyle.buttonFillAlpha),
        colors.onSurface,
      ),
    };
    return PosterPressable(
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        constraints: BoxConstraints(minHeight: minHeight),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(color: fill, borderRadius: AppRadii.pillAll),
        // Com letra grande encolhe um pouco, em vez de quebrar no fim.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: SeasonStyle.text(
              fontSize,
              20,
              weight: FontWeight.w700,
              color: ink,
            ),
          ),
        ),
      ),
    );
  }
}
