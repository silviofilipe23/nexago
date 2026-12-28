import 'package:flutter/material.dart';

/// Os ícones de linha dos desenhos "Palco" e "Folha".
enum PalcoGlyph {
  calendar,
  calendarCheck,
  calendarPlus,
  calendarRemove,
  chat,
  chevron,
  back,
  close,
  route,
  pin,
  clock,
  alert,
}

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
  static const Radius _corner = Radius.circular(2);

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
        PalcoGlyph.back => Path()
          ..moveTo(15, 5.5)
          ..lineTo(8.5, 12)
          ..lineTo(15, 18.5),
        PalcoGlyph.close => _cross(const Rect.fromLTRB(5.5, 5.5, 18.5, 18.5)),
        PalcoGlyph.calendarRemove => _calendar()
          ..addPath(
            _cross(const Rect.fromLTRB(10, 12.8, 14, 16.8)),
            Offset.zero,
          ),
        PalcoGlyph.calendarPlus => _calendarPlus(),
        PalcoGlyph.route => Path()
          ..moveTo(20.5, 3.5)
          ..lineTo(3.5, 10.5)
          ..lineTo(11, 13)
          ..lineTo(13.5, 20.5)
          ..close(),
        PalcoGlyph.pin => _pin(),
        PalcoGlyph.clock => Path()
          ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 8.5))
          ..moveTo(12, 7.5)
          ..lineTo(12, 12.2)
          ..lineTo(15, 14),
        PalcoGlyph.alert => Path()
          ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 9))
          ..moveTo(12, 7.5)
          ..lineTo(12, 12.8)
          ..moveTo(12, 16.3)
          ..lineTo(12, 16.4),
      };

  static Path _cross(Rect r) => Path()
    ..moveTo(r.left, r.top)
    ..lineTo(r.right, r.bottom)
    ..moveTo(r.right, r.top)
    ..lineTo(r.left, r.bottom);

  /// O calendário aberto no canto de baixo, onde entra o mais.
  static Path _calendarPlus() => Path()
    ..moveTo(20, 10)
    ..lineTo(20, 7)
    ..arcToPoint(const Offset(18, 5), radius: _corner, clockwise: false)
    ..lineTo(6, 5)
    ..arcToPoint(const Offset(4, 7), radius: _corner, clockwise: false)
    ..lineTo(4, 18)
    ..arcToPoint(const Offset(6, 20), radius: _corner, clockwise: false)
    ..lineTo(12, 20)
    ..moveTo(4, 9.5)
    ..lineTo(20, 9.5)
    ..moveTo(8.5, 3)
    ..lineTo(8.5, 6.5)
    ..moveTo(15.5, 3)
    ..lineTo(15.5, 6.5)
    ..moveTo(18, 14.5)
    ..lineTo(18, 20.5)
    ..moveTo(15, 17.5)
    ..lineTo(21, 17.5);

  static Path _pin() => Path()
    ..moveTo(12, 21)
    ..cubicTo(12, 21, 19, 15, 19, 9.8)
    ..arcToPoint(
      const Offset(5, 9.8),
      radius: const Radius.circular(7),
      clockwise: false,
    )
    ..cubicTo(5, 15, 12, 21, 12, 21)
    ..close()
    ..addOval(Rect.fromCircle(center: const Offset(12, 9.8), radius: 2.4));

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
