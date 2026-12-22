import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/discovery_spotlight_models.dart';
import '../tournament_cover_image.dart';

/// Luz do palco: a capa do item atual, bem borrada, atrás do baralho.
///
/// No tema escuro ela tinge a tela inteira; no claro fica só um véu, para o
/// painel de baixo continuar legível com as cores do tema.
class SpotlightBackdrop extends StatelessWidget {
  const SpotlightBackdrop({super.key, required this.item});

  /// Fração da altura que a luz ocupa (520 de 844 no desenho).
  static const double _glowHeightFactor = 0.62;

  /// A imagem é borrada: decodificar pequena basta e poupa memória.
  static const int _coverCacheWidth = 96;
  static const double _blurSigma = 34;
  static const Duration _crossFade = Duration(milliseconds: 320);

  final SpotlightItem item;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvas = colors.canvas;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return ColoredBox(
      color: canvas,
      child: Align(
        alignment: Alignment.topCenter,
        child: FractionallySizedBox(
          heightFactor: _glowHeightFactor,
          widthFactor: 1,
          child: ClipRect(
            child: Stack(
              fit: StackFit.expand,
              children: [
                RepaintBoundary(
                  child: AnimatedSwitcher(
                    duration: reduceMotion ? Duration.zero : _crossFade,
                    child: Opacity(
                      key: ValueKey(item.id),
                      opacity: isDark ? 0.8 : 0.22,
                      child: ImageFiltered(
                        imageFilter: ImageFilter.blur(
                          sigmaX: _blurSigma,
                          sigmaY: _blurSigma,
                          tileMode: TileMode.decal,
                        ),
                        child: SizedBox.expand(
                          child: TournamentCoverImage(
                            coverUrl: item.coverUrl,
                            sport: item.sport,
                            memCacheWidth: _coverCacheWidth,
                            placeholder: (_) => const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0, 0.44, 0.82, 1],
                      colors: [
                        canvas.withValues(alpha: 0.36),
                        canvas.withValues(alpha: 0.30),
                        canvas.withValues(alpha: 0.86),
                        canvas,
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
