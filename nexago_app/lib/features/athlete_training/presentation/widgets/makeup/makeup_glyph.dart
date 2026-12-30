import 'package:flutter/material.dart';

/// Os ícones de linha do desenho "Turmas" que o bilhete da aula não tem, na
/// grade de 24.
enum MakeupGlyph { queue, ticket }

class MakeupIcon extends StatelessWidget {
  const MakeupIcon(
    this.glyph, {
    super.key,
    required this.size,
    required this.color,
  });

  final MakeupGlyph glyph;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _GlyphPainter(glyph, color),
  );
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.color);

  final MakeupGlyph glyph;
  final Color color;

  static const double _grid = 24;
  static const double _stroke = 2.4;

  @override
  void paint(Canvas canvas, Size size) => canvas
    ..save()
    ..scale(size.width / _grid)
    ..drawPath(
      switch (glyph) {
        MakeupGlyph.queue => _queue(),
        MakeupGlyph.ticket => _ticket(),
      },
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = _stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    )
    ..restore();

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.color != color;
}

/// As linhas da fila e a seta de quem entra nela.
Path _queue() => Path()
  ..moveTo(4, 7)
  ..lineTo(14, 7)
  ..moveTo(4, 12)
  ..lineTo(14, 12)
  ..moveTo(4, 17)
  ..lineTo(10, 17)
  ..moveTo(18, 9)
  ..lineTo(18, 17)
  ..moveTo(14.5, 13.5)
  ..lineTo(18, 17)
  ..lineTo(21.5, 13.5);

/// O vale picotado dos dois lados.
Path _ticket() => Path()
  ..moveTo(4, 7)
  ..lineTo(20, 7)
  ..lineTo(20, 10.2)
  ..arcToPoint(
    const Offset(20, 13.8),
    radius: const Radius.circular(2),
    clockwise: false,
  )
  ..lineTo(20, 17)
  ..lineTo(4, 17)
  ..lineTo(4, 13.8)
  ..arcToPoint(
    const Offset(4, 10.2),
    radius: const Radius.circular(2),
    clockwise: false,
  )
  ..close()
  ..moveTo(9, 12)
  ..lineTo(11, 14)
  ..lineTo(15, 10);
