import 'package:flutter/material.dart';

/// Os ícones de linha do desenho, na grade de 24.
enum ConsentGlyph {
  person,
  phone,
  level,
  rights,
  clock,
  card,
  document,
  book,
  chevronRight,
  chevronDown,
  external,
  back,
  forward,
}

class ConsentIcon extends StatelessWidget {
  const ConsentIcon(
    this.glyph, {
    super.key,
    required this.size,
    required this.color,
    this.stroke = 1.9,
  });

  final ConsentGlyph glyph;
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

  final ConsentGlyph glyph;
  final Color color;
  final double stroke;

  static const double _grid = 24;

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
    ConsentGlyph.person =>
      Path()
        ..addOval(Rect.fromCircle(center: const Offset(12, 7.5), radius: 4))
        ..moveTo(4.5, 20.5)
        ..cubicTo(5.1, 16.8, 8.1, 14.7, 12, 14.7)
        ..cubicTo(15.9, 14.7, 18.9, 16.8, 19.5, 20.5),
    ConsentGlyph.phone =>
      _round(const Rect.fromLTRB(6, 2.8, 18, 21.2))
        ..moveTo(10.8, 18)
        ..lineTo(13.2, 18),
    ConsentGlyph.level => _lines(const [
      [Offset(5, 20.5), Offset(5, 15.5)],
      [Offset(12, 20.5), Offset(12, 10)],
      [Offset(19, 20.5), Offset(19, 3.5)],
    ]),
    ConsentGlyph.rights =>
      Path()
        ..moveTo(12, 3)
        ..lineTo(19.5, 5.8)
        ..lineTo(19.5, 11.5)
        ..cubicTo(19.5, 16.1, 16.3, 19.4, 12, 21)
        ..cubicTo(7.7, 19.4, 4.5, 16.1, 4.5, 11.5)
        ..lineTo(4.5, 5.8)
        ..close()
        ..moveTo(8.8, 12)
        ..lineTo(11.1, 14.3)
        ..lineTo(15.4, 9.7),
    ConsentGlyph.clock =>
      Path()
        ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 9))
        ..moveTo(12, 7)
        ..lineTo(12, 12.3)
        ..lineTo(15.4, 14.3),
    ConsentGlyph.card =>
      _round(const Rect.fromLTRB(3, 5.5, 21, 18.5))
        ..moveTo(3, 10)
        ..lineTo(21, 10)
        ..moveTo(7, 14.8)
        ..lineTo(10, 14.8),
    ConsentGlyph.document => _document(),
    ConsentGlyph.book =>
      Path()
        ..moveTo(12, 6.5)
        ..cubicTo(10.2, 4.9, 7.4, 4.5, 4, 4.5)
        ..lineTo(4, 18.3)
        ..cubicTo(7.4, 18.3, 10.2, 18.8, 12, 20.5)
        ..cubicTo(13.8, 18.8, 16.6, 18.3, 20, 18.3)
        ..lineTo(20, 4.5)
        ..cubicTo(16.6, 4.5, 13.8, 4.9, 12, 6.5)
        ..lineTo(12, 20.5),
    ConsentGlyph.chevronRight => _lines(const [
      [Offset(9, 5.5), Offset(15.5, 12), Offset(9, 18.5)],
    ]),
    ConsentGlyph.chevronDown => _lines(const [
      [Offset(5.5, 9), Offset(12, 15.5), Offset(18.5, 9)],
    ]),
    ConsentGlyph.external => _lines(const [
      [Offset(8, 16), Offset(16.5, 7.5)],
      [Offset(9, 7.5), Offset(16.5, 7.5), Offset(16.5, 15)],
    ]),
    ConsentGlyph.back => _lines(const [
      [Offset(19.5, 12), Offset(5, 12)],
      [Offset(11, 5.5), Offset(4.5, 12), Offset(11, 18.5)],
    ]),
    ConsentGlyph.forward => _lines(const [
      [Offset(4.5, 12), Offset(19, 12)],
      [Offset(13, 5.5), Offset(19.5, 12), Offset(13, 18.5)],
    ]),
  };

  static Path _document() {
    const corner = Radius.circular(2);
    return Path()
      ..moveTo(13.5, 3)
      ..lineTo(7, 3)
      ..arcToPoint(const Offset(5, 5), radius: corner, clockwise: false)
      ..lineTo(5, 19)
      ..arcToPoint(const Offset(7, 21), radius: corner, clockwise: false)
      ..lineTo(17, 21)
      ..arcToPoint(const Offset(19, 19), radius: corner, clockwise: false)
      ..lineTo(19, 8.5)
      ..close()
      ..moveTo(13.5, 3)
      ..lineTo(13.5, 8.5)
      ..lineTo(19, 8.5)
      ..moveTo(9, 13)
      ..lineTo(15, 13)
      ..moveTo(9, 16.8)
      ..lineTo(13, 16.8);
  }

  static Path _round(Rect rect) =>
      Path()..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(2)));

  static Path _lines(List<List<Offset>> lines) {
    final path = Path();
    for (final line in lines) {
      path.addPolygon(line, false);
    }
    return path;
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.color != color || old.stroke != stroke;
}
