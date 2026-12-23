import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Linha tracejada: o corte da Grande Final na lista (deitada) e na folha
/// "Como pontua" (em pé).
class SeasonDashedLine extends StatelessWidget {
  const SeasonDashedLine({
    super.key,
    required this.color,
    this.axis = Axis.horizontal,
    this.thickness = 2,
    this.dash = 6,
    this.gap = 4,
  });

  final Color color;
  final Axis axis;
  final double thickness;
  final double dash;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final isHorizontal = axis == Axis.horizontal;
    return ExcludeSemantics(
      child: SizedBox(
        width: isHorizontal ? double.infinity : thickness,
        height: isHorizontal ? thickness : double.infinity,
        child: CustomPaint(painter: _DashedLinePainter(color, axis, dash, gap)),
      ),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  const _DashedLinePainter(this.color, this.axis, this.dash, this.gap);

  final Color color;
  final Axis axis;
  final double dash;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final isHorizontal = axis == Axis.horizontal;
    final length = isHorizontal ? size.width : size.height;
    for (var at = 0.0; at < length; at += dash + gap) {
      final extent = math.min(dash, length - at);
      canvas.drawRect(
        isHorizontal
            ? Rect.fromLTWH(at, 0, extent, size.height)
            : Rect.fromLTWH(0, at, size.width, extent),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DashedLinePainter old) =>
      old.color != color ||
      old.axis != axis ||
      old.dash != dash ||
      old.gap != gap;
}
