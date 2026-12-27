import 'package:flutter/material.dart';

import '../../../../../../core/theme/app_colors.dart';
import '../../../../../../core/theme/app_text_scaler.dart';
import '../../../../../../core/theme/app_theme_colors.dart';
import '../../../../../../core/theme/app_typography.dart';

/// Medidas e cores do desenho "Súmula" das Peladas que não têm token.
abstract final class SumulaLook {
  SumulaLook._();

  /// Margem lateral dos cartões e recuo do texto solto (4 a mais).
  static const double gutter = 16;
  static const double textInset = 20;

  static const double cardRadius = 24;

  // Sobre a foto do esporte: iguais nos dois temas, porque ela é sempre escura.
  static const Color ground = Color(0xFF0F0F11);
  static const Color onPhoto = AppColors.onSurface;
  static const Color onPhotoSoft = Color(0xFFD0D0D6);
  static const Color onPhotoFaint = Color(0xFFA8A8B2);

  /// Texto sobre o laranja cheio (medalha do 1º, "Ver pelada").
  static const Color onBrand = Color(0xFF0A0A0A);
  static const List<Color> gold = [Color(0xFFFF8640), AppColors.brand];

  static Color card(AppThemeColors c) => c.isDark ? ground : c.surfaceCard;

  /// Pesos de texto abaixo do principal, do mais forte ao mais fraco. No claro
  /// o cinza do tema já dá AA.
  static Color mid(AppThemeColors c) =>
      c.isDark ? const Color(0xFFD6D6DC) : c.onSurface.withValues(alpha: 0.82);
  static Color quiet(AppThemeColors c) =>
      c.isDark ? const Color(0xFFB8B8C0) : mid(c);
  static Color soft(AppThemeColors c) =>
      c.isDark ? onPhotoFaint : c.onSurfaceMuted;

  /// Preenchimento neutro: derrota, meu time, botão secundário.
  static Color fill(AppThemeColors c, double darkAlpha) =>
      c.onSurface.withValues(alpha: c.isDark ? darkAlpha : darkAlpha * 0.6);

  static Color winFill(AppThemeColors c) =>
      AppColors.win.withValues(alpha: c.isDark ? 0.17 : 0.16);

  static Color ring(AppThemeColors c) =>
      c.onSurface.withValues(alpha: c.isDark ? 0.26 : 0.30);

  static Color dashes(AppThemeColors c) =>
      c.onSurface.withValues(alpha: c.isDark ? 0.34 : 0.42);

  static Color glass(AppThemeColors c) => c.isDark
      ? c.surfaceSheet.withValues(alpha: 0.72)
      : c.canvas.withValues(alpha: 0.80);
  static Color glassLine(AppThemeColors c) =>
      c.onSurface.withValues(alpha: 0.08);
}

/// Texto da súmula nas medidas do desenho: [line] é a altura da linha em
/// pontos, repartida por igual em cima e embaixo da letra.
abstract final class SumulaType {
  SumulaType._();

  static TextStyle sora(
    double size, {
    required double line,
    FontWeight weight = FontWeight.w500,
    double spacing = 0,
    Color? color,
  }) =>
      AppTypography.soraRegular(
        fontSize: size,
        fontWeight: weight,
        letterSpacing: spacing,
        height: line / size,
        color: color,
      ).copyWith(leadingDistribution: TextLeadingDistribution.even);

  /// Números, placares e horários. O espaço da JetBrains Mono é largo demais
  /// dentro de uma frase: sai mais estreito.
  static TextStyle mono(
    double size, {
    required double line,
    FontWeight weight = FontWeight.w700,
    double spacing = 0,
    Color? color,
  }) =>
      AppTypography.mono(
        fontSize: size,
        fontWeight: weight,
        letterSpacing: spacing,
        height: line / size,
        color: color,
      ).copyWith(
        wordSpacing: -0.2 * size,
        leadingDistribution: TextLeadingDistribution.even,
      );
}

/// A Súmula foi desenhada e aprovada nos tamanhos finais de tela, então o
/// texto dela não passa pela redução geral de 90% do app ([AppTextScaler]).
/// A escala de fonte do sistema continua valendo.
class SumulaTextScale extends StatelessWidget {
  const SumulaTextScale({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final scaler = media.textScaler;
    if (scaler is! AppTextScaler) return child;
    return MediaQuery(
      data: media.copyWith(textScaler: scaler.system),
      child: child,
    );
  }
}

/// Quanto o sistema aumentou o texto e qual arranjo cabe nele.
@immutable
class SumulaScale {
  const SumulaScale._(this.factor, this.stacked);

  factory SumulaScale.of(BuildContext context) {
    final factor = MediaQuery.textScalerOf(context).scale(_probe) / _probe;
    return SumulaScale._(
      factor,
      factor > _roomy || MediaQuery.sizeOf(context).width < _narrow,
    );
  }

  /// O corpo de texto mais comum da súmula: no Android a escala não é linear.
  static const double _probe = 13;

  /// Acima daqui as peças em posição fixa não cabem lado a lado: a súmula
  /// empilha e o texto quebra linha em vez de ser cortado.
  static const double _roomy = 1.1;

  /// Abaixo desta largura (320 pontos, ou o zoom de tela do iPhone) também não.
  static const double _narrow = 350;

  final double factor;

  /// Empilha: fonte do sistema grande ou tela muito estreita.
  final bool stacked;

  /// Altura que acompanha o texto, sem encolher abaixo do desenho.
  double grow(double height) => factor > 1 ? height * factor : height;
}

/// Largura de [span] numa linha só, na escala de texto atual.
double sumulaTextWidth(BuildContext context, InlineSpan span) {
  final painter = TextPainter(
    text: span,
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width.ceilToDouble();
}

/// Fio de luz na borda, mais claro em cima, no lugar da borda cinza por igual.
class SumulaEdge extends CustomPainter {
  const SumulaEdge({
    required this.top,
    required this.bottom,
    this.radius = SumulaLook.cardRadius,
  });

  factory SumulaEdge.of(AppThemeColors c) => c.isDark
      ? SumulaEdge(
          top: AppColors.white.withValues(alpha: 0.26),
          bottom: AppColors.white.withValues(alpha: 0.055),
        )
      : SumulaEdge(
          top: c.onSurface.withValues(alpha: 0.08),
          bottom: c.onSurface.withValues(alpha: 0.12),
        );

  final Color top;
  final Color bottom;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(radius)).deflate(0.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bottom],
          // A luz só pega na quina de cima, qualquer que seja a altura.
          stops: [0, (radius / size.height).clamp(0.0, 1.0)],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(SumulaEdge old) =>
      old.top != top || old.bottom != bottom || old.radius != radius;
}
