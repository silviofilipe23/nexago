import 'package:flutter/material.dart';

/// Texto que tenta os [sizes], do maior para o menor, até caber em [maxLines]
/// linhas; no menor, se ainda sobrar, corta com reticências.
class AgendaReviewFittedText extends StatelessWidget {
  const AgendaReviewFittedText(
    this.text, {
    super.key,
    required this.sizes,
    required this.lineHeight,
    required this.maxLines,
    required this.style,
  });

  final String text;
  final List<double> sizes;

  /// Altura de linha em relação ao tamanho.
  final double lineHeight;
  final int maxLines;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scaler = MediaQuery.textScalerOf(context);
      final fitting = sizes.firstWhere(
        (size) => _fits(size, box.maxWidth, scaler),
        orElse: () => sizes.last,
      );
      return Text(
        text,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: _styleAt(fitting),
      );
    },
  );

  TextStyle _styleAt(double size) => style.copyWith(
    fontSize: size,
    height: lineHeight,
    letterSpacing: (style.letterSpacing ?? 0) * size,
  );

  bool _fits(double size, double width, TextScaler scaler) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: _styleAt(size)),
      maxLines: maxLines,
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout(maxWidth: width);
    final fits = !painter.didExceedMaxLines && painter.width <= width;
    painter.dispose();
    return fits;
  }
}
