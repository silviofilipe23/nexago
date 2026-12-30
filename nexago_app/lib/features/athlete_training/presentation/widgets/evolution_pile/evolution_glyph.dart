import 'package:flutter/material.dart';

/// Os ícones do desenho "Treino do mês", na grade de 24.
enum EvolutionGlyph { up, down, left, right, pile }

class EvolutionIcon extends StatelessWidget {
  const EvolutionIcon(
    this.glyph, {
    super.key,
    required this.size,
    required this.color,
    this.stroke = 2.6,
  });

  final EvolutionGlyph glyph;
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

  final EvolutionGlyph glyph;
  final Color color;
  final double stroke;

  static const double _grid = 24;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..save()
      ..scale(size.width / _grid);
    switch (glyph) {
      case EvolutionGlyph.up:
        canvas.drawPath(_corner(6, 15, 12, 9, 18, 15), line);
      case EvolutionGlyph.down:
        canvas.drawPath(_corner(6, 9, 12, 15, 18, 9), line);
      case EvolutionGlyph.left:
        canvas.drawPath(_corner(15, 5, 8, 12, 15, 19), line);
      case EvolutionGlyph.right:
        canvas.drawPath(_corner(9, 5, 16, 12, 9, 19), line);
      case EvolutionGlyph.pile:
        canvas
          ..drawRRect(
            RRect.fromLTRBR(3, 3, 21, 14, const Radius.circular(3)),
            Paint()..color = color,
          )
          ..drawPath(_edge(5, 17.2, 18), line)
          ..drawPath(_edge(7.5, 21, 21.8), line);
    }
    canvas.restore();
  }

  static Path _corner(
    double x1,
    double y1,
    double x2,
    double y2,
    double x3,
    double y3,
  ) => Path()
    ..moveTo(x1, y1)
    ..lineTo(x2, y2)
    ..lineTo(x3, y3);

  /// A borda de uma carta de trás, simétrica no eixo da grade.
  static Path _edge(double x, double top, double bottom) => Path()
    ..moveTo(x, top)
    ..quadraticBezierTo(x + 0.6, bottom, x + 2, bottom)
    ..lineTo(_grid - x - 2, bottom)
    ..quadraticBezierTo(_grid - x - 0.6, bottom, _grid - x, top);

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.color != color || old.stroke != stroke;
}

/// A bandeira que marca o foco do professor.
class EvolutionFlag extends StatelessWidget {
  const EvolutionFlag({
    super.key,
    required this.size,
    required this.fill,
    required this.stroke,
  });

  final double size;
  final Color fill;
  final Color stroke;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _FlagPainter(fill, stroke));
}

class _FlagPainter extends CustomPainter {
  const _FlagPainter(this.fill, this.stroke);

  final Color fill;
  final Color stroke;

  static const double _grid = 16;

  @override
  void paint(Canvas canvas, Size size) {
    final cloth = Path()
      ..moveTo(3, 2)
      ..lineTo(12.5, 2)
      ..lineTo(10.1, 5.5)
      ..lineTo(12.5, 9)
      ..lineTo(3, 9);
    final line = Paint()
      ..color = stroke
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..save()
      ..scale(size.width / _grid)
      ..drawPath(cloth, Paint()..color = fill)
      ..drawPath(cloth, line)
      ..drawLine(const Offset(3, 1.5), const Offset(3, 15), line)
      ..restore();
  }

  @override
  bool shouldRepaint(_FlagPainter old) =>
      old.fill != fill || old.stroke != stroke;
}

/// O triângulo de quem subiu ou caiu.
class EvolutionArrow extends StatelessWidget {
  const EvolutionArrow({
    super.key,
    required this.isUp,
    required this.size,
    required this.color,
  });

  final bool isUp;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _ArrowPainter(isUp, color));
}

class _ArrowPainter extends CustomPainter {
  const _ArrowPainter(this.isUp, this.color);

  final bool isUp;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final tip = size.height * (isUp ? 0.1 : 0.9);
    final base = size.height - tip;
    canvas.drawPath(
      Path()
        ..moveTo(size.width / 2, tip)
        ..lineTo(size.width * 0.96, base)
        ..lineTo(size.width * 0.04, base)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_ArrowPainter old) =>
      old.isUp != isUp || old.color != color;
}
