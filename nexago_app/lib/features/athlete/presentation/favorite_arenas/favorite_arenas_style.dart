import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';

/// Cores do cartão. Ele é um objeto escuro nos dois temas: o texto fica sobre
/// a foto da arena, que pode ser qualquer uma, e quem garante o contraste é o
/// véu escuro. O que está fora do cartão usa `context.themeColors`.
abstract final class FavoriteCardColors {
  static const Color ink = AppColors.onSurface;
  static final Color soft = AppColors.onSurface.withValues(alpha: 0.86);
  static final Color hint = AppColors.onSurface.withValues(alpha: 0.72);

  /// Pé do cartão com foto: a imagem some aqui, atrás dos botões.
  static const Color base = AppColors.surfaceRaised;
  static const Color scrim = AppColors.surfaceCard;
  static final Color glass = AppColors.surfaceSheet.withValues(alpha: 0.72);
  static final Color glassEdge = AppColors.white.withValues(alpha: 0.08);
  static final Color quietButton = AppColors.white.withValues(alpha: 0.13);

  /// Coração do app (#E53935) um tom mais claro, para o vidro escuro.
  static const Color heart = Color(0xFFF0443F);
}

abstract final class FavoriteCardText {
  /// Nos títulos apertados o espaço da Sora quase some; isto o devolve.
  static const double wordSpacing = 2;

  static TextStyle get name => AppTypography.soraRegular(
        fontSize: 27,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
        height: 34 / 27,
        color: FavoriteCardColors.ink,
      ).copyWith(wordSpacing: wordSpacing);

  static TextStyle get rating => AppTypography.mono(
        fontSize: 14,
        height: 20 / 14,
        color: AppColors.white,
      );

  static TextStyle get meta => AppTypography.soraRegular(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        height: 20 / 13,
        color: FavoriteCardColors.soft,
      );

  static TextStyle get sports => AppTypography.soraRegular(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 20 / 14,
        color: FavoriteCardColors.soft,
      );

  static TextStyle get price => AppTypography.mono(
        fontSize: 24,
        letterSpacing: -0.8,
        height: 28 / 24,
        color: AppColors.white,
      );

  static TextStyle get time => AppTypography.mono(
        fontSize: 54,
        letterSpacing: -3,
        height: 56 / 54,
        color: AppColors.white,
      );

  static TextStyle get hint => AppTypography.soraRegular(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 16 / 12,
        color: FavoriteCardColors.hint,
      );

  static TextStyle get tag => AppTypography.soraRegular(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: FavoriteCardColors.soft,
      );

  static TextStyle get full => AppTypography.soraRegular(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        height: 24 / 18,
        color: FavoriteCardColors.ink,
      );

  static TextStyle button(Color color) => AppTypography.soraRegular(
        fontSize: 16,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.3,
        color: color,
      );
}
