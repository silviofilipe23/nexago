import 'package:flutter/widgets.dart';

/// Os desenhos do palco: traço redondo, numa grade de 24.
enum ScoreboardStageGlyph {
  chevron,
  ball,
  bell,
  expand,
  shrink,
  next,
  previous,
  close,
}

class ScoreboardStageIcon extends StatelessWidget {
  const ScoreboardStageIcon(
    this.glyph, {
    super.key,
    required this.color,
    this.size = 18,
    this.strokeWidth = 2.2,
    this.filled = false,
  });

  final ScoreboardStageGlyph glyph;
  final Color color;
  final double size;

  /// Na grade de 24.
  final double strokeWidth;
  final bool filled;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _GlyphPainter(
      glyph: glyph,
      color: color,
      strokeWidth: strokeWidth,
      filled: filled,
    ),
  );
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter({
    required this.glyph,
    required this.color,
    required this.strokeWidth,
    required this.filled,
  });

  static const _grid = 24.0;

  final ScoreboardStageGlyph glyph;
  final Color color;
  final double strokeWidth;
  final bool filled;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / _grid);
    final path = _pathOf(glyph);
    if (filled) canvas.drawPath(path, Paint()..color = color);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph ||
      old.color != color ||
      old.strokeWidth != strokeWidth ||
      old.filled != filled;
}

Path _lines(List<List<Offset>> strokes) =>
    strokes.fold(Path(), (path, points) => path..addPolygon(points, false));

Path _pathOf(ScoreboardStageGlyph glyph) => switch (glyph) {
  ScoreboardStageGlyph.chevron => _lines(const [
    [Offset(9, 6), Offset(15, 12), Offset(9, 18)],
  ]),
  ScoreboardStageGlyph.next => _lines(const [
    [Offset(5, 12), Offset(19, 12)],
    [Offset(12, 5), Offset(19, 12), Offset(12, 19)],
  ]),
  ScoreboardStageGlyph.previous => _lines(const [
    [Offset(19, 12), Offset(5, 12)],
    [Offset(12, 19), Offset(5, 12), Offset(12, 5)],
  ]),
  ScoreboardStageGlyph.close => _lines(const [
    [Offset(6, 6), Offset(18, 18)],
    [Offset(18, 6), Offset(6, 18)],
  ]),
  ScoreboardStageGlyph.expand => _lines(const [
    [Offset(8, 4), Offset(4, 4), Offset(4, 8)],
    [Offset(16, 4), Offset(20, 4), Offset(20, 8)],
    [Offset(8, 20), Offset(4, 20), Offset(4, 16)],
    [Offset(16, 20), Offset(20, 20), Offset(20, 16)],
  ]),
  ScoreboardStageGlyph.shrink => _lines(const [
    [Offset(4, 8), Offset(8, 8), Offset(8, 4)],
    [Offset(20, 8), Offset(16, 8), Offset(16, 4)],
    [Offset(4, 16), Offset(8, 16), Offset(8, 20)],
    [Offset(20, 16), Offset(16, 16), Offset(16, 20)],
  ]),
  ScoreboardStageGlyph.ball =>
    Path()
      ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 9.5))
      ..moveTo(12, 12)
      ..cubicTo(12, 8, 14, 5, 17, 4)
      ..moveTo(12, 12)
      ..cubicTo(15.5, 14, 18.5, 14, 21, 12)
      ..moveTo(12, 12)
      ..cubicTo(8.5, 14, 7, 17, 7.5, 20.5)
      ..moveTo(3.5, 9)
      ..cubicTo(6.5, 7.5, 9.5, 8.5, 12, 12),
  ScoreboardStageGlyph.bell =>
    Path()
      ..moveTo(6, 9)
      ..arcToPoint(const Offset(18, 9), radius: const Radius.circular(6))
      ..cubicTo(18, 15, 20.5, 16, 20.5, 16)
      ..lineTo(3.5, 16)
      ..cubicTo(3.5, 16, 6, 15, 6, 9)
      ..close()
      ..moveTo(10, 20)
      ..arcToPoint(
        const Offset(14, 20),
        radius: const Radius.circular(2.2),
        clockwise: false,
      ),
};
