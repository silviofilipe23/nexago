import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Os ícones de traço do Focus, desenhados numa grade de 24.
///
/// São próprios porque o dock marca a seção ativa engrossando o MESMO traço, o
/// que uma fonte de ícones não faz, e porque a chave e a rota não têm
/// equivalente no Material.
enum FocusGlyph {
  clock,
  rows,
  bracket,
  phases,
  pin,
  dice,
  route,
  share,
  arrow,
  sparkle,
  megaphone,
  lock,
  ball,
  play,
  bell,
  bellOn,
}

class FocusGlyphIcon extends StatelessWidget {
  const FocusGlyphIcon(
    this.glyph, {
    super.key,
    required this.color,
    this.size = 22,
    this.strokeWidth = 2,
  });

  final FocusGlyph glyph;
  final Color color;
  final double size;

  /// Na grade de 24, então o traço acompanha o tamanho.
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _GlyphPainter(glyph, color, strokeWidth),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.color, this.strokeWidth);

  final FocusGlyph glyph;
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = color;

    void lines(List<List<Offset>> polylines) {
      final path = Path();
      for (final points in polylines) {
        path.addPolygon(points, false);
      }
      canvas.drawPath(path, stroke);
    }

    void dots(List<Offset> centers, double radius) {
      for (final c in centers) {
        canvas.drawCircle(c, radius, fill);
      }
    }

    switch (glyph) {
      case FocusGlyph.clock:
        canvas.drawCircle(const Offset(12, 12), 8.5, stroke);
        lines(const [
          [Offset(12, 7.5), Offset(12, 12), Offset(15, 14)],
        ]);
      case FocusGlyph.rows:
        lines(const [
          [Offset(5, 6), Offset(19, 6)],
          [Offset(5, 12), Offset(19, 12)],
          [Offset(5, 18), Offset(14, 18)],
        ]);
      case FocusGlyph.bracket:
        lines(const [
          [Offset(4, 5), Offset(9, 5), Offset(9, 11), Offset(20, 11)],
          [Offset(4, 17), Offset(9, 17), Offset(9, 11)],
        ]);
      case FocusGlyph.phases:
        lines(const [
          [Offset(3.5, 5), Offset(5, 4), Offset(5, 8)],
          [Offset(10, 6), Offset(20, 6)],
          [Offset(10, 12), Offset(20, 12)],
          [Offset(10, 18), Offset(20, 18)],
        ]);
        dots(const [Offset(4.6, 12), Offset(4.6, 18)], strokeWidth * 0.75);
      case FocusGlyph.pin:
        canvas.drawPath(
          Path()
            ..moveTo(12, 21)
            ..cubicTo(12, 21, 19, 14.8, 19, 9.5)
            ..arcToPoint(
              const Offset(5, 9.5),
              radius: const Radius.circular(7),
              clockwise: false,
            )
            ..cubicTo(5, 14.8, 12, 21, 12, 21)
            ..close(),
          stroke,
        );
        canvas.drawCircle(const Offset(12, 9.5), 2.5, stroke);
      case FocusGlyph.dice:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(3.5, 3.5, 17, 17),
            const Radius.circular(4),
          ),
          stroke,
        );
        dots(const [
          Offset(8.25, 8.25),
          Offset(15.75, 8.25),
          Offset(12, 12),
          Offset(8.25, 15.75),
          Offset(15.75, 15.75),
        ], 1.5);
      case FocusGlyph.route:
        canvas.drawCircle(const Offset(6, 18.5), 2.5, stroke);
        canvas.drawCircle(const Offset(18, 5.5), 2.5, stroke);
        const bend = Radius.circular(3.25);
        canvas.drawPath(
          Path()
            ..moveTo(8.5, 18.5)
            ..lineTo(16, 18.5)
            ..arcToPoint(const Offset(16, 12), radius: bend, clockwise: false)
            ..lineTo(8, 12)
            ..arcToPoint(const Offset(8, 5.5), radius: bend)
            ..lineTo(15.5, 5.5),
          stroke,
        );
      case FocusGlyph.share:
        const corner = Radius.circular(2);
        lines(const [
          [Offset(12, 15), Offset(12, 4)],
          [Offset(8, 7.5), Offset(12, 3.5), Offset(16, 7.5)],
        ]);
        canvas.drawPath(
          Path()
            ..moveTo(5, 12.5)
            ..lineTo(5, 18)
            ..arcToPoint(const Offset(7, 20), radius: corner, clockwise: false)
            ..lineTo(17, 20)
            ..arcToPoint(const Offset(19, 18), radius: corner, clockwise: false)
            ..lineTo(19, 12.5),
          stroke,
        );
      case FocusGlyph.arrow:
        lines(const [
          [Offset(5, 12), Offset(19, 12)],
          [Offset(13, 6), Offset(19, 12), Offset(13, 18)],
        ]);
      case FocusGlyph.sparkle:
        canvas.drawPath(
          Path()
            ..moveTo(11, 4)
            ..quadraticBezierTo(12, 11.5, 19, 13)
            ..quadraticBezierTo(12, 14.5, 11, 22)
            ..quadraticBezierTo(10, 14.5, 3, 13)
            ..quadraticBezierTo(10, 11.5, 11, 4)
            ..close(),
          stroke,
        );
        lines(const [
          [Offset(19, 3), Offset(19, 7)],
          [Offset(17, 5), Offset(21, 5)],
        ]);
      case FocusGlyph.megaphone:
        canvas.drawPath(
          Path()
            ..moveTo(4, 10)
            ..lineTo(4, 14)
            ..lineTo(7, 14)
            ..lineTo(15, 18.5)
            ..lineTo(15, 5.5)
            ..lineTo(7, 10)
            ..close(),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(18.5, 9.5)
            ..arcToPoint(
              const Offset(18.5, 14.5),
              radius: const Radius.circular(4),
            ),
          stroke,
        );
      case FocusGlyph.lock:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(5, 10.5, 14, 10),
            const Radius.circular(2.5),
          ),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(8, 10.5)
            ..lineTo(8, 7.5)
            ..arcTo(
              Rect.fromCircle(center: const Offset(12, 7.5), radius: 4),
              math.pi,
              math.pi,
              false,
            )
            ..lineTo(16, 10.5),
          stroke,
        );
      case FocusGlyph.ball:
        canvas.drawCircle(const Offset(12, 12), 8.5, stroke);
        canvas.drawPath(
          Path()
            ..moveTo(12, 12)
            ..cubicTo(12, 8, 14, 5.5, 17, 5)
            ..moveTo(12, 12)
            ..cubicTo(15.5, 14, 18.5, 13.5, 20, 13)
            ..moveTo(12, 12)
            ..cubicTo(8.5, 14, 7.5, 17, 9, 20),
          stroke,
        );
      case FocusGlyph.play:
        canvas.drawPath(
          Path()
            ..moveTo(8, 5.5)
            ..lineTo(8, 18.5)
            ..lineTo(18.5, 12)
            ..close(),
          stroke,
        );
      case FocusGlyph.bell || FocusGlyph.bellOn:
        final body = Path()
          ..moveTo(6.5, 10)
          ..arcToPoint(
            const Offset(17.5, 10),
            radius: const Radius.circular(5.5),
          )
          ..cubicTo(17.5, 15, 19.5, 16, 19.5, 16)
          ..lineTo(4.5, 16)
          ..cubicTo(4.5, 16, 6.5, 15, 6.5, 10)
          ..close();
        // Ligado, o sino fica cheio e ganha as ondas: a forma muda, e não só a
        // cor, porque as duas pílulas são escuras.
        if (glyph == FocusGlyph.bellOn) {
          canvas.drawPath(body, fill);
          canvas.drawPath(
            Path()
              ..moveTo(5, 2.5)
              ..quadraticBezierTo(2.5, 5, 2.5, 8.5)
              ..moveTo(19, 2.5)
              ..quadraticBezierTo(21.5, 5, 21.5, 8.5),
            stroke,
          );
        }
        canvas.drawPath(body, stroke);
        canvas.drawPath(
          Path()
            ..moveTo(10, 19.5)
            ..arcToPoint(
              const Offset(14, 19.5),
              radius: const Radius.circular(2.2),
              clockwise: false,
            ),
          stroke,
        );
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph ||
      old.color != color ||
      old.strokeWidth != strokeWidth;
}
