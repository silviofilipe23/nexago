import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Facho de luz que desce do alto do palco até o tampo do bloco aceso.
class PodiumBeamPainter extends CustomPainter {
  const PodiumBeamPainter({
    required this.center,
    required this.width,
    required this.height,
    required this.color,
    this.blurSigma = 10,
  });

  /// Aberturas do cone (frações da largura) em cima e na base.
  static const double _mouthHalf = 0.10;
  static const double _baseHalf = 0.38;
  static const double _fadeStart = 0.08;

  final double center;
  final double width;
  final double height;
  final Color color;

  /// Maciez da borda: maior no facho largo da final por jogar.
  final double blurSigma;

  @override
  void paint(Canvas canvas, Size size) {
    if (color.a == 0 || height <= 0) return;
    final cone = Path()
      ..moveTo(center - width * _mouthHalf, 0)
      ..lineTo(center + width * _mouthHalf, 0)
      ..lineTo(center + width * _baseHalf, height)
      ..lineTo(center - width * _baseHalf, height)
      ..close();
    canvas.drawPath(
      cone,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, height * _fadeStart),
          Offset(0, height),
          [color.withValues(alpha: 0), color],
        )
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, blurSigma),
    );
  }

  @override
  bool shouldRepaint(PodiumBeamPainter old) =>
      old.center != center ||
      old.width != width ||
      old.height != height ||
      old.color != color ||
      old.blurSigma != blurSigma;
}
