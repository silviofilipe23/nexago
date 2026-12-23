import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../tournament_cover_image.dart';

/// Capa do modo lista (topo, "Seus torneios" e miniaturas), decodificada
/// perto do tamanho exibido e, no evento concluído, sem cor.
class SpotlightListCover extends StatelessWidget {
  const SpotlightListCover({
    super.key,
    required this.coverUrl,
    required this.sport,
    required this.width,
    required this.height,
    this.alignment = Alignment.center,
    this.dimmed = false,
  });

  final String? coverUrl;
  final String sport;

  /// Tamanho lógico da área pintada.
  final double width;
  final double height;

  /// Faixa da foto que fica à vista quando ela é mais larga que a área.
  final Alignment alignment;
  final bool dimmed;

  /// Escala de cinza a 55% de brilho, como a miniatura do protótipo.
  static const ColorFilter dimmedFilter = ColorFilter.matrix(<double>[
    0.1169, 0.3934, 0.0397, 0, 0, //
    0.1169, 0.3934, 0.0397, 0, 0, //
    0.1169, 0.3934, 0.0397, 0, 0, //
    0, 0, 0, 1, 0, //
  ]);

  @override
  Widget build(BuildContext context) {
    // A foto deitada cobre a área pela altura: decodificar só pela largura
    // da miniatura deixaria a capa borrada.
    final decodeWidth = math.max(width, height * 16 / 9) *
        MediaQuery.devicePixelRatioOf(context);

    final cover = SizedBox(
      width: width,
      height: height,
      child: FittedBox(
        fit: BoxFit.cover,
        alignment: alignment,
        clipBehavior: Clip.hardEdge,
        child: SizedBox(
          width: math.max(width, height * 16 / 9),
          height: height,
          child: TournamentCoverImage(
            coverUrl: coverUrl,
            sport: sport,
            memCacheWidth: decodeWidth.round(),
            placeholder: (_) => const _CoverPlaceholder(),
          ),
        ),
      ),
    );
    if (!dimmed) return cover;
    return ColorFiltered(colorFilter: dimmedFilter, child: cover);
  }
}

/// Escuro nos dois temas: sempre há texto branco por cima da capa.
class _CoverPlaceholder extends StatelessWidget {
  const _CoverPlaceholder();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [
            Color.alphaBlend(
              AppColors.brand.withValues(alpha: 0.32),
              AppColors.surfaceRaised,
            ),
            AppColors.surfaceRaised,
          ],
        ),
      ),
    );
  }
}
