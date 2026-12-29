import 'package:flutter/material.dart';

import '../../../domain/not_going_note.dart';

/// Os ícones de linha do desenho "Recado", na grade de 24.
enum NotGoingGlyph {
  work,
  health,
  travel,
  other,
  clock,
  giveBack,
  info,
  alert,
  pencil,
  person,
  check,
  close;

  static NotGoingGlyph ofReason(String id) => switch (id) {
    'work' => work,
    'health' => health,
    'travel' => travel,
    _ => other,
  };

  /// `null` para o "+1", que é escrito.
  static NotGoingGlyph? ofMark(NotGoingMark mark) => switch (mark) {
    NotGoingMark.plusOne => null,
    NotGoingMark.giveBack => giveBack,
    NotGoingMark.clock => clock,
    NotGoingMark.info => info,
  };
}

class NotGoingIcon extends StatelessWidget {
  const NotGoingIcon(
    this.glyph, {
    super.key,
    required this.size,
    required this.color,
    this.stroke = 2.2,
  });

  final NotGoingGlyph glyph;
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

  final NotGoingGlyph glyph;
  final Color color;
  final double stroke;

  static const double _grid = 24;

  @override
  void paint(Canvas canvas, Size size) => canvas
    ..save()
    ..scale(size.width / _grid)
    ..drawPath(
      _path(glyph),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    )
    ..restore();

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.color != color || old.stroke != stroke;
}

Path _path(NotGoingGlyph glyph) => switch (glyph) {
  NotGoingGlyph.work => _lines(const [
    [Offset(9, 8.5), Offset(9, 5), Offset(15, 5), Offset(15, 8.5)],
    [Offset(4, 13), Offset(20, 13)],
  ])..addRect(const Rect.fromLTRB(4, 8.5, 20, 19.5)),
  NotGoingGlyph.health => _health(),
  NotGoingGlyph.travel => _travel(),
  NotGoingGlyph.other =>
    Path()
      ..addOval(_dot(5.3, 12, 0.8))
      ..addOval(_dot(12, 12, 0.8))
      ..addOval(_dot(18.7, 12, 0.8)),
  NotGoingGlyph.clock => _lines(const [
    [Offset(12, 7.5), Offset(12, 12), Offset(15, 14)],
  ])..addOval(_dot(12, 12, 8.5)),
  NotGoingGlyph.giveBack =>
    _lines(const [
        [Offset(8, 5), Offset(3.5, 9.5), Offset(8, 14)],
      ])
      ..moveTo(4, 9.5)
      ..lineTo(15, 9.5)
      ..arcToPoint(const Offset(15, 19.5), radius: const Radius.circular(5))
      ..lineTo(9, 19.5),
  NotGoingGlyph.info => _lines(const [
    [Offset(12, 11), Offset(12, 16.5)],
    [Offset(12, 7.5), Offset(12, 7.6)],
  ])..addOval(_dot(12, 12, 9)),
  NotGoingGlyph.alert => _lines(const [
    [Offset(12, 7.5), Offset(12, 13)],
    [Offset(12, 16.5), Offset(12, 16.6)],
  ])..addOval(_dot(12, 12, 9)),
  NotGoingGlyph.pencil => _lines(const [
    [
      Offset(4, 20),
      Offset(5, 15.5),
      Offset(16.5, 4),
      Offset(20, 7.5),
      Offset(8.5, 19),
      Offset(4, 20),
    ],
    [Offset(14, 6.5), Offset(17.5, 10)],
  ]),
  NotGoingGlyph.person =>
    Path()
      ..addOval(_dot(12, 8.5, 3.5))
      ..moveTo(5, 19.5)
      ..cubicTo(5.5, 15.5, 8.5, 14, 12, 14)
      ..cubicTo(15.5, 14, 18.5, 15.5, 19, 19.5),
  NotGoingGlyph.check => _lines(const [
    [Offset(5, 12.5), Offset(10, 17.5), Offset(19, 7.5)],
  ]),
  NotGoingGlyph.close => _lines(const [
    [Offset(6, 6), Offset(18, 18)],
    [Offset(18, 6), Offset(6, 18)],
  ]),
};

Rect _dot(double x, double y, double radius) =>
    Rect.fromCircle(center: Offset(x, y), radius: radius);

Path _lines(List<List<Offset>> lines) {
  final path = Path();
  for (final points in lines) {
    path.addPolygon(points, false);
  }
  return path;
}

Path _health() {
  const lobe = Radius.circular(4.5);
  return _lines(const [
      [Offset(12, 9.5), Offset(12, 14.5)],
      [Offset(9.5, 12), Offset(14.5, 12)],
    ])
    ..moveTo(12, 20)
    ..cubicTo(5, 15.5, 3.5, 11.5, 3.5, 9)
    ..arcToPoint(const Offset(12, 7), radius: lobe)
    ..arcToPoint(const Offset(20.5, 9), radius: lobe)
    ..cubicTo(20.5, 11.5, 19, 15.5, 12, 20)
    ..close();
}

Path _travel() => Path()
  ..moveTo(17.8, 19.2)
  ..lineTo(16, 11)
  ..lineTo(19.5, 7.5)
  ..cubicTo(21, 6, 21.5, 4, 21, 3)
  ..cubicTo(20, 2.5, 18, 3, 16.5, 4.5)
  ..lineTo(13, 8)
  ..lineTo(4.8, 6.2)
  ..cubicTo(4.3, 6.1, 3.9, 6.3, 3.7, 6.7)
  ..lineTo(3.4, 7.2)
  ..cubicTo(3.2, 7.7, 3.3, 8.2, 3.7, 8.5)
  ..lineTo(9, 12)
  ..lineTo(7, 15)
  ..lineTo(4, 15)
  ..lineTo(3, 16)
  ..lineTo(6, 18)
  ..lineTo(8, 21)
  ..lineTo(9, 20)
  ..lineTo(9, 17)
  ..lineTo(12, 15)
  ..lineTo(15.5, 20.3)
  ..cubicTo(15.8, 20.7, 16.3, 20.8, 16.8, 20.6)
  ..lineTo(17.3, 20.4)
  ..cubicTo(17.7, 20.1, 17.9, 19.7, 17.8, 19.2)
  ..close();
