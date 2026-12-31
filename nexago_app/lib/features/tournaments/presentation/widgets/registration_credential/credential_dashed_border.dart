import 'package:flutter/material.dart';

/// Contorno tracejado de papel ainda não laminado.
class CredentialDashedBorder extends StatelessWidget {
  const CredentialDashedBorder({
    super.key,
    required this.color,
    required this.radius,
    this.width = 2,
  });

  final Color color;
  final double radius;
  final double width;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(
      size: Size.infinite,
      painter: _DashPainter(color, radius, width),
    ),
  );
}

class _DashPainter extends CustomPainter {
  const _DashPainter(this.color, this.radius, this.width);

  final Color color;
  final double radius;
  final double width;

  static const double _dash = 6;
  static const double _gap = 5;

  @override
  void paint(Canvas canvas, Size size) {
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(width / 2),
          Radius.circular(radius - width / 2),
        ),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    for (final metric in outline.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += _dash + _gap) {
        canvas.drawPath(metric.extractPath(at, at + _dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) =>
      old.color != color || old.radius != radius || old.width != width;
}
