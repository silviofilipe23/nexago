import 'package:flutter/material.dart';

/// Ícones de traço do desenho, numa caixa de 24.
enum AccountCreatedGlyph { mail, chevronUp, ball, bars, person, arrow }

class AccountCreatedIcon extends StatelessWidget {
  const AccountCreatedIcon(
    this.glyph, {
    super.key,
    required this.size,
    required this.color,
    this.stroke = 2,
  });

  final AccountCreatedGlyph glyph;
  final double size;
  final Color color;
  final double stroke;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: _GlyphPainter(glyph, color, stroke),
      );
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.color, this.stroke);

  final AccountCreatedGlyph glyph;
  final Color color;
  final double stroke;

  static Path _path(AccountCreatedGlyph glyph) => switch (glyph) {
        AccountCreatedGlyph.mail => Path()
          ..addRRect(
            RRect.fromLTRBR(3, 5.5, 21, 18.5, const Radius.circular(2.5)),
          )
          ..moveTo(3.8, 7)
          ..lineTo(12, 13)
          ..lineTo(20.2, 7),
        AccountCreatedGlyph.chevronUp => Path()
          ..moveTo(6, 14.5)
          ..lineTo(12, 8.5)
          ..lineTo(18, 14.5),
        AccountCreatedGlyph.ball => Path()
          ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 9))
          ..moveTo(12, 12)
          ..cubicTo(12, 8, 14, 5, 17.5, 4.8)
          ..moveTo(12, 12)
          ..cubicTo(8.5, 14, 5, 13.3, 3.3, 10.5)
          ..moveTo(12, 12)
          ..cubicTo(15.5, 14, 16.5, 17.5, 15.2, 20.4),
        AccountCreatedGlyph.bars => Path()
          ..moveTo(5, 19)
          ..lineTo(5, 14.5)
          ..moveTo(12, 19)
          ..lineTo(12, 10)
          ..moveTo(19, 19)
          ..lineTo(19, 5),
        AccountCreatedGlyph.person => Path()
          ..addOval(Rect.fromCircle(center: const Offset(12, 8), radius: 4))
          ..moveTo(4.5, 20.5)
          ..cubicTo(5, 16.5, 8, 14.8, 12, 14.8)
          ..cubicTo(16, 14.8, 19, 16.5, 19.5, 20.5),
        AccountCreatedGlyph.arrow => Path()
          ..moveTo(4.5, 12)
          ..lineTo(19, 12)
          ..moveTo(13, 5.5)
          ..lineTo(19.5, 12)
          ..lineTo(13, 18.5),
      };

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..scale(size.width / 24)
      ..drawPath(
        _path(glyph),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = color,
      );
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.color != color || old.stroke != stroke;
}
