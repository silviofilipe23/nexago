import 'dart:math' as math;

import 'package:flutter/material.dart';

const int _ticks = 19;
const double _tickHeight = 2;
const double _minorTick = 9;
const double _majorTick = 14;

/// Régua vertical entre a posição de baixo e a de cima. O traço longo marca
/// [progress]; os traços acima dele, o que falta, ficam apagados.
class HubMosaicRankingRuler extends StatelessWidget {
  const HubMosaicRankingRuler({
    super.key,
    required this.color,
    required this.fadedColor,
    this.progress,
  });

  static const double width = 24;

  final Color color;
  final Color fadedColor;

  /// De 0 a 1. Nulo = sem posição: régua toda apagada e sem marca.
  final double? progress;

  /// Traço marcado, contado de baixo para cima.
  static int markedTick(double progress) =>
      (progress.clamp(0, 1) * (_ticks - 1)).round();

  @override
  Widget build(BuildContext context) {
    final progress = this.progress;
    return CustomPaint(
      size: const Size(width, double.infinity),
      painter: _RulerPainter(
        marked: progress == null ? null : markedTick(progress),
        color: color,
        fadedColor: fadedColor,
      ),
    );
  }
}

class _RulerPainter extends CustomPainter {
  const _RulerPainter({
    required this.marked,
    required this.color,
    required this.fadedColor,
  });

  final int? marked;
  final Color color;
  final Color fadedColor;

  @override
  void paint(Canvas canvas, Size size) {
    final step = math.max(0.0, size.height - _tickHeight) / (_ticks - 1);
    final marked = this.marked;
    for (var i = 0; i < _ticks; i++) {
      final length = i == marked
          ? size.width
          : i % 3 == 0
              ? _majorTick
              : _minorTick;
      final isReached = marked != null && i <= marked;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            size.width - length,
            size.height - _tickHeight - i * step,
            length,
            _tickHeight,
          ),
          const Radius.circular(_tickHeight / 2),
        ),
        Paint()..color = isReached ? color : fadedColor,
      );
    }
  }

  @override
  bool shouldRepaint(_RulerPainter old) =>
      old.marked != marked ||
      old.color != color ||
      old.fadedColor != fadedColor;
}
