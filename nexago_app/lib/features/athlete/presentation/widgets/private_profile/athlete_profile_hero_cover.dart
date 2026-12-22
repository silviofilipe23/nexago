import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nexago_app/core/layout/nexa_breakpoints.dart';
import 'package:nexago_app/core/media/profile_image_crop_config.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/system_ui_overlay_style.dart';
import 'package:nexago_app/features/athlete/presentation/public_profile/widgets/profile_photo_viewer.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/athlete_profile_cover_image.dart';

/// Capa do perfil privado, com o véu do tema. Amplia ao toque só quando a
/// foto é do atleta: a arte do esporte não tem o que mostrar em tela cheia.
class AthleteProfileHeroCover extends StatelessWidget {
  const AthleteProfileHeroCover({
    super.key,
    required this.coverPhotoUrl,
    required this.sportFirestoreId,
  });

  static const _lightBottomRadius = BorderRadius.vertical(
    bottom: Radius.circular(28),
  );

  final String? coverPhotoUrl;
  final String? sportFirestoreId;

  /// Mesma regra da capa pública: a proporção do recorte do upload, com a
  /// altura parando de crescer na largura de leitura (tablet).
  static double heightFor(double width) =>
      math.min(width, NexaBreakpoints.readableContentWidth) /
      ProfileImageCropTargetX.coverAspectRatio;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final url = coverPhotoUrl?.trim() ?? '';

    final cover = ClipRRect(
      borderRadius: colors.isDark ? BorderRadius.zero : _lightBottomRadius,
      child: Stack(
        fit: StackFit.expand,
        children: [
          AthleteProfileCoverImage(
            coverPhotoUrl: coverPhotoUrl,
            sportFirestoreId: sportFirestoreId,
          ),
          DecoratedBox(decoration: BoxDecoration(gradient: _veil(colors))),
        ],
      ),
    );

    // Barra de status clara enquanto a capa está embaixo dela, inclusive no
    // tema claro: o topo da foto é sempre escurecido.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemUiOverlayForBrightness(Brightness.dark),
      child: url.isEmpty
          ? cover
          : Semantics(
              button: true,
              label: 'Ampliar foto de capa',
              // `GestureDetector`, e não `InkWell`: o respingo ficaria
              // escondido atrás da foto e do véu.
              child: GestureDetector(
                onTap: () => openProfilePhotoViewer(context, photoUrls: [url]),
                child: cover,
              ),
            ),
    );
  }

  /// No escuro o pé dissolve no canvas; no claro a capa termina num corte.
  static LinearGradient _veil(AppThemeColors colors) {
    const ink = AppColors.canvas;
    final canvas = colors.canvas;
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: colors.isDark
          ? [
              ink.withValues(alpha: 0.50),
              ink.withValues(alpha: 0),
              canvas.withValues(alpha: 0),
              canvas.withValues(alpha: 0.86),
              canvas,
            ]
          : [
              ink.withValues(alpha: 0.50),
              ink.withValues(alpha: 0),
              ink.withValues(alpha: 0),
              ink.withValues(alpha: 0.35),
            ],
      stops: colors.isDark
          ? const [0, 0.30, 0.46, 0.86, 1]
          : const [0, 0.30, 0.60, 1],
    );
  }
}

/// Botão redondo de vidro sobre a foto: cores fixas nos dois temas.
class AthleteProfileHeroGlassButton extends StatelessWidget {
  const AthleteProfileHeroGlassButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.showDot = false,
  });

  static const _size = 44.0;
  static const _dotSize = 8.0;
  static const _dotInset = 9.0;
  static const _blurSigma = 10.0;

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  /// Ponto laranja de pendência.
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        child: ClipOval(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: _blurSigma, sigmaY: _blurSigma),
            child: Material(
              color: AppColors.canvas.withValues(alpha: 0.48),
              shape: CircleBorder(
                side: BorderSide(color: AppColors.white.withValues(alpha: 0.2)),
              ),
              child: InkWell(
                onTap: onTap,
                customBorder: const CircleBorder(),
                child: SizedBox.square(
                  dimension: _size,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(icon, size: 20, color: AppColors.white),
                      if (showDot)
                        const Positioned(
                          top: _dotInset,
                          right: _dotInset,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: AppColors.brand,
                              shape: BoxShape.circle,
                            ),
                            child: SizedBox.square(dimension: _dotSize),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
