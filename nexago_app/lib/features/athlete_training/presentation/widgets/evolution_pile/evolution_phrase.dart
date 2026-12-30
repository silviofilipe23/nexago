import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';

/// A frase da carta no maior corpo que cabe, com as linhas equilibradas.
class EvolutionPhrase extends StatefulWidget {
  const EvolutionPhrase(
    this.text, {
    super.key,
    required this.width,
    required this.height,
    required this.color,
    this.isTall = false,
  });

  final String text;
  final double width;
  final double height;
  final Color color;

  /// Sem nota embaixo, a frase pode ocupar várias linhas grandes.
  final bool isTall;

  @override
  State<EvolutionPhrase> createState() => _EvolutionPhraseState();
}

/// O corpo, a largura e as linhas da frase no lugar que ela tem.
typedef _Fit = ({double px, double width, int lines});

class _EvolutionPhraseState extends State<EvolutionPhrase> {
  /// Só para uma linha.
  static const double _headline = 36;
  static const List<double> _tall = [34, 28, 23, 20, 17, 15];
  static const List<double> _short = [_headline, 28, 23, 20, 17, 15];
  static const double _line = 1.1;
  static const double _balanceStep = 6;

  static TextStyle _style(double px, Color color) => ClassTicketText.sora(
    px,
    weight: FontWeight.w800,
    color: color,
    spacing: -px * 0.046,
    line: px * _line,
  );

  /// Medir custa vários layouts de texto, e a carta se redesenha a cada quadro
  /// do arrasto: só mede de novo quando o lugar muda.
  Object? _measuredFor;
  _Fit? _fit;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final place = (
      widget.text,
      widget.width,
      widget.height,
      widget.isTall,
      scaler,
      Directionality.of(context),
    );
    final fit = place == _measuredFor
        ? _fit ?? _measure(scaler)
        : _measure(scaler);
    _measuredFor = place;
    _fit = fit;
    return SizedBox(
      width: fit.width,
      child: Text(
        widget.text,
        maxLines: fit.lines,
        overflow: TextOverflow.ellipsis,
        style: _style(fit.px, widget.color),
      ),
    );
  }

  _Fit _measure(TextScaler scaler) {
    final EvolutionPhrase(:text, :width, :height, :isTall) = widget;
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: scaler,
    );
    double measure(double px, double maxWidth) {
      painter
        ..text = TextSpan(text: text, style: _style(px, widget.color))
        ..layout(maxWidth: maxWidth);
      return painter.height;
    }

    // Palavra maior que a linha quebraria no meio.
    bool fits(double px) =>
        measure(px, width) <= height &&
        painter.minIntrinsicWidth <= width &&
        (px < _headline || painter.computeLineMetrics().length == 1);
    final sizes = isTall ? _tall : _short;

    final px = sizes.firstWhere(fits, orElse: () => sizes.last);
    final tall = measure(px, width);
    final word = painter.minIntrinsicWidth;
    var narrow = width;
    while (narrow - _balanceStep >= word &&
        measure(px, narrow - _balanceStep) <= tall) {
      narrow -= _balanceStep;
    }
    final lines = math.max(
      1,
      height ~/ (scaler.scale(ClassTicketText.size(px)) * _line),
    );
    painter.dispose();
    return (px: px, width: narrow, lines: lines);
  }
}
