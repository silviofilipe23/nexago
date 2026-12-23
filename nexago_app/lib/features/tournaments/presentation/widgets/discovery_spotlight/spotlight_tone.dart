import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/discovery_spotlight_models.dart';

/// Cor de um [SpotlightTone] sobre superfície do tema (claro ou escuro).
Color spotlightToneColor(BuildContext context, SpotlightTone tone) {
  final colors = context.themeColors;
  return switch (tone) {
    SpotlightTone.brand => colors.brandText,
    SpotlightTone.win => colors.win,
    SpotlightTone.pending => colors.pending,
    SpotlightTone.live => colors.live,
    SpotlightTone.invite => colors.invite,
    SpotlightTone.neutral => colors.onSurface,
    SpotlightTone.muted => colors.onSurfaceMuted,
  };
}

/// Cor de um [SpotlightTone] sobre foto escurecida (pôster, capa): sempre a
/// versão do tema escuro, porque o fundo é escuro nos dois temas.
Color spotlightToneOnPhoto(SpotlightTone tone) {
  return switch (tone) {
    SpotlightTone.brand => AppColors.brand,
    SpotlightTone.win => AppColors.win,
    SpotlightTone.pending => AppColors.pending,
    SpotlightTone.live => AppColors.live,
    SpotlightTone.invite => AppColors.invite,
    SpotlightTone.neutral => AppColors.white,
    SpotlightTone.muted => const Color(0xFFC9C9D1),
  };
}

/// Botão redondo de vidro da tela (voltar, buscar, filtros, alternar modo).
///
/// [onPhoto] liga o vidro escuro com ícone branco, para quando o botão fica
/// sobre o fundo do palco; desligado, usa as superfícies do tema.
class SpotlightGlassButton extends StatelessWidget {
  const SpotlightGlassButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
    this.onPhoto = true,
    this.size = 48,
    this.badgeCount = 0,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onTap;
  final bool onPhoto;
  final double size;

  /// Número no canto (filtros ativos). 0 = sem selo.
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final fill = onPhoto
        ? AppColors.black.withValues(alpha: 0.42)
        : colors.surfaceRaised;
    final border = onPhoto
        ? AppColors.white.withValues(alpha: 0.16)
        : colors.outline.withValues(alpha: 0.5);
    final iconColor = onPhoto ? AppColors.white : colors.onSurface;

    final button = ClipOval(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Material(
          color: fill,
          shape: CircleBorder(side: BorderSide(color: border)),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox.square(
              dimension: size,
              child: Icon(icon, size: 22, color: iconColor),
            ),
          ),
        ),
      ),
    );

    return Semantics(
      button: true,
      label: badgeCount > 0
          ? '$semanticLabel, $badgeCount ${badgeCount == 1 ? 'ativo' : 'ativos'}'
          : semanticLabel,
      onTap: onTap,
      excludeSemantics: true,
      child: badgeCount <= 0
          ? button
          : Stack(
              clipBehavior: Clip.none,
              children: [
                button,
                Positioned(
                  top: -2,
                  right: -2,
                  child: Container(
                    constraints: const BoxConstraints(
                      minWidth: 18,
                      minHeight: 18,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: AppColors.brand,
                      borderRadius: BorderRadius.all(Radius.circular(999)),
                    ),
                    child: Text(
                      '$badgeCount',
                      style: const TextStyle(
                        fontSize: 11,
                        height: 1.2,
                        fontWeight: FontWeight.w800,
                        color: AppColors.black,
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
