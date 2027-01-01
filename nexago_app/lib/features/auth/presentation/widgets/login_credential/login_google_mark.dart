import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// O G do Google nas quatro cores dele.
class LoginGoogleMark extends StatelessWidget {
  const LoginGoogleMark({super.key, this.size = 19});

  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: const _GoogleMarkPainter(),
      );
}

class _GoogleMarkPainter extends CustomPainter {
  const _GoogleMarkPainter();

  static const Color _blue = Color(0xFF4285F4);
  static const Color _green = Color(0xFF34A853);
  static const Color _yellow = Color(0xFFFBBC05);
  static const Color _red = Color(0xFFEA4335);

  /// Onde cada cor começa e quanto anda, em graus, a partir da direita.
  static const List<(Color, double, double)> _arcs = [
    (_blue, 0, 48),
    (_green, 47, 104),
    (_yellow, 150, 58),
    (_red, 207, 110),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width * 0.2;
    final ring = (Offset.zero & size).deflate(width / 2);
    for (final (color, from, sweep) in _arcs) {
      canvas.drawArc(
        ring,
        from * math.pi / 180,
        sweep * math.pi / 180,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..color = color,
      );
    }
    canvas.drawRect(
      Rect.fromLTWH(
        size.width * 0.5,
        size.height / 2 - width / 2,
        size.width * 0.5,
        width,
      ),
      Paint()..color = _blue,
    );
  }

  @override
  bool shouldRepaint(_GoogleMarkPainter old) => false;
}
