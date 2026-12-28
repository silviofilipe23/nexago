import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Largura de [span] numa linha só, na escala [scaler].
double palcoTextWidth(InlineSpan span, TextScaler scaler) {
  final painter = TextPainter(
    text: span,
    textDirection: TextDirection.ltr,
    textScaler: scaler,
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width.ceilToDouble();
}

/// [style] encolhido por [factor], na mesma altura de linha.
TextStyle palcoShrunk(TextStyle style, double factor) => factor >= 1
    ? style
    : style.copyWith(
        fontSize: style.fontSize! * factor,
        letterSpacing: (style.letterSpacing ?? 0) * factor,
        height: style.height == null ? null : style.height! / factor,
      );

/// Uma linha que cede um pouco antes de cortar: sem espaço, a letra encolhe
/// até [_floor] do tamanho do desenho (a fonte grande do sistema cede
/// primeiro); só abaixo disso entram as reticências.
class PalcoFitText extends StatelessWidget {
  const PalcoFitText(this.text, {super.key, required this.style});

  final String text;

  /// Com `fontSize` e `height`.
  final TextStyle style;

  static const double _floor = 0.85;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final scaler = MediaQuery.textScalerOf(context);
          final size = style.fontSize!;
          final needed =
              palcoTextWidth(TextSpan(text: text, style: style), scaler);
          final least = math.min(1.0, _floor * size / scaler.scale(size));
          final factor = needed <= constraints.maxWidth
              ? 1.0
              : math.max(least, constraints.maxWidth / needed);
          return Text(
            text,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: palcoShrunk(style, factor),
          );
        },
      );
}
