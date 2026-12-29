import 'package:flutter/material.dart';

/// Texto de até [maxLines] linhas de comprimento parecido: quando quebra, não
/// deixa uma palavra sozinha embaixo.
class TicketBalancedText extends StatelessWidget {
  const TicketBalancedText(
    this.text, {
    super.key,
    required this.style,
    this.maxLines,
  });

  /// Precisão da busca, em px.
  static const double _tolerance = 1;

  final String text;
  final TextStyle style;
  final int? maxLines;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        // O Align solta a largura: dentro de um Expanded ela viria fixa.
        builder: (context, constraints) => Align(
          alignment: AlignmentDirectional.topStart,
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: widthFor(
                context,
                text: text,
                style: style,
                available: constraints.maxWidth,
                maxLines: maxLines,
              ),
            ),
            child: Text(
              text,
              maxLines: maxLines,
              overflow: maxLines == null ? null : TextOverflow.ellipsis,
              style: style,
            ),
          ),
        ),
      );

  /// A menor largura que ainda dá o mesmo número de linhas de [available].
  ///
  /// Para quem já sabe a própria largura: o [LayoutBuilder] não mede dentro de
  /// um [IntrinsicHeight].
  static double widthFor(
    BuildContext context, {
    required String text,
    required TextStyle style,
    required double available,
    int? maxLines,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    );
    int linesAt(double width) =>
        (painter..layout(maxWidth: width)).computeLineMetrics().length;
    final lines = linesAt(available);
    if (lines < 2 || lines > (maxLines ?? lines)) {
      painter.dispose();
      return available;
    }
    var tooNarrow = available / lines / 2;
    var fits = available;
    while (fits - tooNarrow > _tolerance) {
      final middle = (fits + tooNarrow) / 2;
      if (linesAt(middle) <= lines) {
        fits = middle;
      } else {
        tooNarrow = middle;
      }
    }
    painter.dispose();
    return fits.ceilToDouble().clamp(0, available);
  }
}
