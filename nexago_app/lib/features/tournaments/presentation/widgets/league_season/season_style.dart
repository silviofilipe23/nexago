import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/discovery_spotlight_models.dart';
import '../discovery_spotlight/spotlight_tone.dart';

/// Letra e superfícies comuns às páginas da temporada.
abstract final class SeasonStyle {
  SeasonStyle._();

  /// Respiro interno do cartão da página.
  static const double cardPadding = 20;

  /// Alvo mínimo de toque.
  static const double minTap = 44;

  /// Alfa do preenchimento neutro (discos, botões, degraus) sobre o cartão.
  static const double fillAlpha = 0.10;
  static const double buttonFillAlpha = 0.12;

  /// Cinza de apoio sobre foto escurecida, nos dois temas.
  static Color get photoSecondary => spotlightToneOnPhoto(SpotlightTone.muted);

  /// Sora com a altura de linha em pontos. O espaço da linha fica dividido por
  /// igual em cima e embaixo, senão os números grandes descem.
  static TextStyle text(
    double size,
    double line, {
    FontWeight weight = FontWeight.w500,
    Color? color,
    double? spacing,
  }) => AppTypography.soraRegular(
    fontSize: size,
    fontWeight: weight,
    color: color,
    letterSpacing: spacing,
    height: line / size,
  ).copyWith(leadingDistribution: TextLeadingDistribution.even);

  /// Preenchimento neutro opaco sobre o cartão, para disco que cobre outro.
  static Color solidFill(AppThemeColors colors) => Color.alphaBlend(
    colors.onSurface.withValues(alpha: fillAlpha),
    colors.surfaceRaised,
  );
}
