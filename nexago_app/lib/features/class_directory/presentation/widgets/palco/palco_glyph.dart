import 'package:flutter/material.dart';

/// Os ícones de linha do desenho "Palco".
enum PalcoGlyph { calendar, calendarCheck, chat, chevron }

class PalcoIcon extends StatelessWidget {
  const PalcoIcon(
    this.glyph, {
    super.key,
    required this.size,
    required this.color,
    this.stroke = 2.2,
  });

  final PalcoGlyph glyph;
  final double size;
  final Color color;

  /// Espessura na grade de 24 do desenho.
  final double stroke;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: _GlyphPainter(glyph, color, stroke),
      );
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.color, this.stroke);

  final PalcoGlyph glyph;
  final Color color;
  final double stroke;

  static const double _grid = 24;
  static const Radius _bubble = Radius.circular(8.2);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / _grid)
      ..drawPath(
        _path(),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      )
      ..restore();
  }

  Path _path() => switch (glyph) {
        PalcoGlyph.calendar => _calendar(),
        PalcoGlyph.calendarCheck => _calendar()
          ..moveTo(9, 14.8)
          ..lineTo(11.2, 17)
          ..lineTo(15.2, 12.8),
        PalcoGlyph.chat => Path()
          ..moveTo(20.5, 11.7)
          ..arcToPoint(const Offset(8.5, 19), radius: _bubble)
          ..lineTo(4, 20.3)
          ..lineTo(5.3, 16)
          ..arcToPoint(
            const Offset(20.5, 11.7),
            radius: _bubble,
            largeArc: true,
          )
          ..close(),
        PalcoGlyph.chevron => Path()
          ..moveTo(9, 5.5)
          ..lineTo(15.5, 12)
          ..lineTo(9, 18.5),
      };

  static Path _calendar() => Path()
    ..addRRect(RRect.fromLTRBR(4, 5, 20, 20, const Radius.circular(2)))
    ..moveTo(4, 9.5)
    ..lineTo(20, 9.5)
    ..moveTo(8.5, 3)
    ..lineTo(8.5, 6.5)
    ..moveTo(15.5, 3)
    ..lineTo(15.5, 6.5);

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.color != color || old.stroke != stroke;
}
