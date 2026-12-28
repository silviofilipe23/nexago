import 'package:flutter/material.dart';

/// Os ícones de linha do desenho "Ingresso", na grade de 24.
enum ClassTicketGlyph {
  back,
  flip,
  check,
  close,
  scanCheck,
  directions,
  calendarAdd,
  story,
  pin,
  star,
}

class ClassTicketIcon extends StatelessWidget {
  const ClassTicketIcon(
    this.glyph, {
    super.key,
    required this.size,
    required this.color,
    this.stroke = 2,
    this.fill,
  });

  final ClassTicketGlyph glyph;
  final double size;
  final Color color;
  final double stroke;
  final Color? fill;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _GlyphPainter(glyph, color, stroke, fill),
  );
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.color, this.stroke, this.fill);

  final ClassTicketGlyph glyph;
  final Color color;
  final double stroke;
  final Color? fill;

  static const double _grid = 24;

  @override
  void paint(Canvas canvas, Size size) {
    final path = _path(glyph);
    final inside = fill;
    canvas
      ..save()
      ..scale(size.width / _grid);
    if (inside != null) canvas.drawPath(path, Paint()..color = inside);
    canvas
      ..drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph ||
      old.color != color ||
      old.stroke != stroke ||
      old.fill != fill;
}

Path _path(ClassTicketGlyph glyph) => switch (glyph) {
  ClassTicketGlyph.back => _lines(const [
    [Offset(19.5, 12), Offset(5, 12)],
    [Offset(11, 5.5), Offset(4.5, 12), Offset(11, 18.5)],
  ]),
  ClassTicketGlyph.flip => _flip(),
  ClassTicketGlyph.check => _lines(const [
    [Offset(5, 12.8), Offset(10, 17.5), Offset(19.5, 7)],
  ]),
  ClassTicketGlyph.close => _lines(const [
    [Offset(7, 7), Offset(17, 17)],
    [Offset(17, 7), Offset(7, 17)],
  ]),
  ClassTicketGlyph.scanCheck => _scanCheck(),
  ClassTicketGlyph.directions => _lines(const [
    [Offset(20, 4), Offset(13.5, 20), Offset(10.8, 13.2), Offset(4, 10.5)],
  ])..close(),
  ClassTicketGlyph.calendarAdd => _lines(const [
    [Offset(4, 9.5), Offset(20, 9.5)],
    [Offset(8.5, 3), Offset(8.5, 6.5)],
    [Offset(15.5, 3), Offset(15.5, 6.5)],
    [Offset(12, 12.5), Offset(12, 17)],
    [Offset(9.75, 14.75), Offset(14.25, 14.75)],
  ])..addRRect(RRect.fromLTRBR(4, 5, 20, 20, const Radius.circular(2))),
  ClassTicketGlyph.story => _lines(const [
    [Offset(2.5, 7), Offset(2.5, 17)],
    [Offset(21.5, 7), Offset(21.5, 17)],
  ])..addRRect(RRect.fromLTRBR(6, 4, 18, 20, const Radius.circular(2))),
  ClassTicketGlyph.pin =>
    Path()
      ..moveTo(12, 21)
      ..cubicTo(8, 17, 5.5, 13.6, 5.5, 10.3)
      ..arcToPoint(const Offset(18.5, 10.3), radius: const Radius.circular(6.5))
      ..cubicTo(18.5, 13.6, 16, 17, 12, 21)
      ..close()
      ..addOval(Rect.fromCircle(center: const Offset(12, 10.3), radius: 2.3)),
  ClassTicketGlyph.star => _lines(const [
    [
      Offset(12, 3.6),
      Offset(14.6, 8.9),
      Offset(20.4, 9.7),
      Offset(16.2, 13.8),
      Offset(17.2, 19.6),
      Offset(12, 16.9),
      Offset(6.8, 19.6),
      Offset(7.8, 13.8),
      Offset(3.6, 9.7),
      Offset(9.4, 8.9),
    ],
  ])..close(),
};

Path _lines(List<List<Offset>> lines) {
  final path = Path();
  for (final points in lines) {
    path.addPolygon(points, false);
  }
  return path;
}

Path _flip() => Path()
  ..moveTo(9.5, 15.8)
  ..cubicTo(5.9, 15.4, 3.2, 13.9, 3.2, 12)
  ..cubicTo(3.2, 9.7, 7.1, 7.8, 12, 7.8)
  ..cubicTo(16.9, 7.8, 20.8, 9.7, 20.8, 12)
  ..cubicTo(20.8, 13.9, 18.1, 15.4, 14.5, 15.8)
  ..moveTo(11.8, 12.9)
  ..lineTo(14.7, 15.8)
  ..lineTo(11.8, 18.7);

Path _scanCheck() {
  const corner = Radius.circular(2);
  return Path()
    ..moveTo(4, 9)
    ..lineTo(4, 6)
    ..arcToPoint(const Offset(6, 4), radius: corner)
    ..lineTo(9, 4)
    ..moveTo(15, 4)
    ..lineTo(18, 4)
    ..arcToPoint(const Offset(20, 6), radius: corner)
    ..lineTo(20, 9)
    ..moveTo(20, 15)
    ..lineTo(20, 18)
    ..arcToPoint(const Offset(18, 20), radius: corner)
    ..lineTo(15, 20)
    ..moveTo(9, 20)
    ..lineTo(6, 20)
    ..arcToPoint(const Offset(4, 18), radius: corner)
    ..lineTo(4, 15)
    ..moveTo(8.5, 12.3)
    ..lineTo(11, 14.8)
    ..lineTo(15.5, 9.8);
}
