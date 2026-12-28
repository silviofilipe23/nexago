import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';

/// Medidas e cores do desenho "Imersiva" que não têm token.
abstract final class JogarLook {
  JogarLook._();

  /// Raio dos cards da superfície.
  static const double cardRadius = 28;

  /// Recuo da superfície e do card de favoritas até os ladrilhos.
  static const double surfaceInset = 14;
  static const double tileInset = 6;

  /// Concêntrico com [cardRadius].
  static const double tileRadius = cardRadius - tileInset;

  // Sobre foto: iguais nos dois temas, porque a foto é sempre escura.

  /// Fundo do palco e véu das fotos.
  static const Color ground = AppColors.canvas;
  static const Color onPhoto = AppColors.white;
  static const Color onPhotoMuted = Color(0xFFDAD5D3);

  /// Texto e seta sobre o laranja cheio do botão do palco.
  static const Color onBrand = Color(0xFF1A0700);

  /// Ícone sobre os quadrados de cor cheia.
  static const Color onVivid = Color(0xFF0E0E11);

  /// Superfície que sobe por cima do palco: clareia no alto, no escuro.
  static Color surfaceTop(AppThemeColors colors) =>
      colors.isDark ? colors.surfaceRaised : colors.canvas;

  static Color surfaceBase(AppThemeColors colors) =>
      colors.isDark ? colors.surfaceCard : colors.canvas;

  /// Card sobre a superfície: um degrau acima dela em cada tema.
  static Color card(AppThemeColors colors) =>
      colors.isDark ? colors.surfaceSheet : colors.surfaceCard;
}

/// Fio de luz na borda, mais claro em cima: no lugar da borda cinza por igual,
/// separa o card do fundo como se a luz viesse do alto.
class JogarEdgeLight extends CustomPainter {
  const JogarEdgeLight({
    required this.radius,
    required this.top,
    required this.bottom,
    this.reach,
  });

  /// O fio dos cards da superfície. No claro é a borda de sempre.
  factory JogarEdgeLight.card(
    AppThemeColors colors, {
    double radius = JogarLook.cardRadius,
  }) {
    final borderRadius = BorderRadius.circular(radius);
    return colors.isDark
        ? JogarEdgeLight(
            radius: borderRadius,
            top: AppColors.white.withValues(alpha: 0.14),
            bottom: AppColors.white.withValues(alpha: 0.05),
          )
        : JogarEdgeLight(
            radius: borderRadius,
            top: colors.onSurfaceMuted.withValues(alpha: 0.12),
            bottom: colors.onSurfaceMuted.withValues(alpha: 0.18),
          );
  }

  final BorderRadius radius;
  final Color top;
  final Color bottom;

  /// Até onde a luz de cima desce antes de virar [bottom]. `null` usa a altura
  /// toda da peça.
  final double? reach;

  static const double _width = 1;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRRect(
      radius.toRRect(rect).deflate(_width / 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _width
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bottom],
        ).createShader(
          Rect.fromLTWH(0, 0, size.width, reach ?? size.height),
        ),
    );
  }

  @override
  bool shouldRepaint(JogarEdgeLight old) =>
      old.radius != radius ||
      old.top != top ||
      old.bottom != bottom ||
      old.reach != reach;
}
