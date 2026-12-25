import 'package:flutter/widgets.dart';

/// Texto que aparece inteiro: quebra até [maxLines] com linhas equilibradas
/// e, se ainda não couber, diminui até [minFontSize]. Só então corta.
///
/// O ajuste é medido na largura e no corpo do encaixe ([maxWidth],
/// [fitFontSize]) e guardado: durante o arraste só o corpo desenhado muda.
class ScoreboardStageText extends StatefulWidget {
  const ScoreboardStageText(
    this.text, {
    super.key,
    required this.style,
    required this.maxWidth,
    required this.fitFontSize,
    this.minFontSize = 12,
    this.maxLines = 1,
    this.textAlign = TextAlign.center,
  });

  final String text;

  /// Com `fontSize`: o corpo desenhado agora, antes do ajuste.
  final TextStyle style;
  final double maxWidth;
  final double fitFontSize;
  final double minFontSize;
  final int maxLines;
  final TextAlign textAlign;

  @override
  State<ScoreboardStageText> createState() => _ScoreboardStageTextState();
}

class _ScoreboardStageTextState extends State<ScoreboardStageText> {
  static const _fontStep = 0.5;
  static const _balancePrecision = 2.0;

  late ({double factor, double width}) _fit = _measure();

  @override
  void didUpdateWidget(ScoreboardStageText old) {
    super.didUpdateWidget(old);
    final sameFit =
        old.text == widget.text &&
        old.maxWidth == widget.maxWidth &&
        old.fitFontSize == widget.fitFontSize &&
        old.minFontSize == widget.minFontSize &&
        old.maxLines == widget.maxLines &&
        old.style.fontWeight == widget.style.fontWeight;
    if (!sameFit) _fit = _measure();
  }

  ({double factor, double width}) _measure() {
    final painter = TextPainter(
      textDirection: TextDirection.ltr,
      textAlign: widget.textAlign,
      maxLines: widget.maxLines,
    );
    try {
      var size = widget.fitFontSize;
      while (!_fits(painter, size, widget.maxWidth) &&
          size > widget.minFontSize) {
        size -= _fontStep;
      }
      return (
        factor: size / widget.fitFontSize,
        width: _balancedWidth(painter, size),
      );
    } finally {
      painter.dispose();
    }
  }

  bool _fits(TextPainter painter, double size, double width) {
    painter
      ..text = TextSpan(
        text: widget.text,
        style: widget.style.copyWith(fontSize: size),
      )
      ..layout(maxWidth: width);
    // Palavra mais larga que a caixa quebraria no meio.
    return !painter.didExceedMaxLines && painter.minIntrinsicWidth <= width;
  }

  /// A menor caixa que ainda dá o mesmo número de linhas.
  double _balancedWidth(TextPainter painter, double size) {
    if (!_fits(painter, size, widget.maxWidth)) return widget.maxWidth;
    final lines = painter.computeLineMetrics().length;
    if (lines < 2) return widget.maxWidth;
    var narrow = widget.maxWidth / 2;
    var wide = widget.maxWidth;
    while (wide - narrow > _balancePrecision) {
      final middle = (narrow + wide) / 2;
      final fits =
          _fits(painter, size, middle) &&
          painter.computeLineMetrics().length <= lines;
      if (fits) {
        wide = middle;
      } else {
        narrow = middle;
      }
    }
    return wide;
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.style.fontSize ?? widget.fitFontSize;
    return SizedBox(
      width: _fit.width,
      child: Text(
        widget.text,
        textAlign: widget.textAlign,
        maxLines: widget.maxLines,
        overflow: TextOverflow.ellipsis,
        textScaler: TextScaler.noScaling,
        style: widget.style.copyWith(fontSize: size * _fit.factor),
      ),
    );
  }
}
