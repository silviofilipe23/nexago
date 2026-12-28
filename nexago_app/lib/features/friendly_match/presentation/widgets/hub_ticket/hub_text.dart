import 'package:flutter/widgets.dart';

import '../../../../../core/theme/app_typography.dart';

TextStyle hubSora(
  double size,
  FontWeight weight,
  Color color, {
  required double spacing,
  required double line,
}) =>
    AppTypography.soraRegular(
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: spacing,
      height: line / size,
    );

TextStyle hubMono(double size, FontWeight weight, Color color) =>
    AppTypography.mono(
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: 0,
      height: 1,
    );

/// Largura que [text] ocupa numa linha, já com a escala de texto da tela.
double hubTextWidth(BuildContext context, String text, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: DefaultTextStyle.of(context).style.merge(style),
    ),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  // Meio pixel de folga: a soma arredondada não pode cortar a última letra.
  return width + 0.5;
}
