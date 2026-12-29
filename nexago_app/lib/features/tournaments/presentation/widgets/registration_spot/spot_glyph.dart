import 'package:flutter/material.dart';

/// Os ícones de linha do desenho "Vaga", na grade de 24.
enum SpotGlyph { back, forward, chevron, plus, check, lock, bookmark, alert }

class SpotIcon extends StatelessWidget {
  const SpotIcon(
    this.glyph, {
    super.key,
    required this.size,
    required this.color,
    this.stroke = 2.4,
  });

  final SpotGlyph glyph;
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

  final SpotGlyph glyph;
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

Path _path(SpotGlyph glyph) => switch (glyph) {
  SpotGlyph.back => _lines(const [
    [Offset(19.5, 12), Offset(5, 12)],
    [Offset(11, 5.5), Offset(4.5, 12), Offset(11, 18.5)],
  ]),
  SpotGlyph.forward => _lines(const [
    [Offset(4.5, 12), Offset(19, 12)],
    [Offset(13, 5.5), Offset(19.5, 12), Offset(13, 18.5)],
  ]),
  SpotGlyph.chevron => _lines(const [
    [Offset(9, 5.5), Offset(15.5, 12), Offset(9, 18.5)],
  ]),
  SpotGlyph.plus => _lines(const [
    [Offset(12, 4.5), Offset(12, 19.5)],
    [Offset(4.5, 12), Offset(19.5, 12)],
  ]),
  SpotGlyph.check => _lines(const [
    [Offset(5, 12.5), Offset(10, 17.5), Offset(19.5, 7.5)],
  ]),
  SpotGlyph.lock =>
    Path()
      ..addRRect(RRect.fromLTRBR(5, 11, 19, 20, const Radius.circular(1.5)))
      ..moveTo(8, 11)
      ..lineTo(8, 8)
      ..arcToPoint(const Offset(16, 8), radius: const Radius.circular(4))
      ..lineTo(16, 11),
  SpotGlyph.bookmark => _lines(const [
    [
      Offset(7, 4.5),
      Offset(17, 4.5),
      Offset(17, 19.5),
      Offset(12, 15.8),
      Offset(7, 19.5),
      Offset(7, 4.5),
    ],
  ]),
  SpotGlyph.alert => _lines(const [
    [Offset(12, 7.5), Offset(12, 13)],
    [Offset(12, 16.5), Offset(12, 16.6)],
  ])..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 9)),
};

Path _lines(List<List<Offset>> lines) {
  final path = Path();
  for (final points in lines) {
    path.addPolygon(points, false);
  }
  return path;
}
