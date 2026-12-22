import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/discovery_spotlight_models.dart';

/// Botão redondo que troca pôsteres por lista e vice-versa.
///
/// [mode] é o modo ATUAL: o ícone e o rótulo anunciam o outro, que é para
/// onde o toque leva.
class SpotlightModeToggleButton extends StatelessWidget {
  const SpotlightModeToggleButton({
    super.key,
    required this.mode,
    required this.onTap,
    this.onPhoto = true,
  });

  static const double size = 56;

  final DiscoveryViewMode mode;
  final VoidCallback onTap;

  /// Sobre o palco escuro: folha escura com ícone claro, sem depender do
  /// tema. Desligado, usa as superfícies do tema.
  final bool onPhoto;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final toList = mode == DiscoveryViewMode.posters;
    final fill = onPhoto ? AppColors.surfaceSheet : colors.surfaceSheet;
    final ink = onPhoto ? AppColors.onSurface : colors.onSurface;
    final line = onPhoto
        ? AppColors.white.withValues(alpha: 0.14)
        : colors.outline.withValues(alpha: 0.5);

    return Semantics(
      button: true,
      label: toList ? 'Ver em lista' : 'Ver em pôsteres',
      onTap: onTap,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: AppColors.black.withValues(alpha: onPhoto ? 0.5 : 0.18),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Material(
          color: fill,
          shape: CircleBorder(side: BorderSide(color: line)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox.square(
              dimension: size,
              child: Icon(
                toList
                    ? Icons.format_list_bulleted_rounded
                    : Icons.view_carousel_rounded,
                size: 22,
                color: ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
