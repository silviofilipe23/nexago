import 'package:flutter/material.dart';

/// Ícones de linha do palco, na grade de 24 do desenho.
enum PulsoGlyph {
  sand,
  net,
  light,
  service,
  locker,
  water,
  parking,
  pencil,
  back,
  check;

  /// Os sete primeiros seguem a ordem das listas de opções da avaliação.
  static PulsoGlyph forTag(int index) =>
      PulsoGlyph.values[index.clamp(0, PulsoGlyph.parking.index)];
}

class PulsoIcon extends StatelessWidget {
  const PulsoIcon(
    this.glyph, {
    super.key,
    required this.color,
    this.size = 22,
    this.stroke = 1.9,
  });

  final PulsoGlyph glyph;
  final Color color;
  final double size;

  /// Espessura na grade de 24.
  final double stroke;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: _GlyphPainter(glyph, color, stroke),
      );
}

/// Contorno da estrela na grade de 24.
Path pulsoStarPath() => _line(const [
      (12, 3.3), (14.7, 8.9), (20.8, 9.7), (16.3, 14), (17.4, 20.1), //
      (12, 17.2), (6.6, 20.1), (7.7, 14), (3.2, 9.7), (9.3, 8.9),
    ])
      ..close();

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.color, this.stroke);

  final PulsoGlyph glyph;
  final Color color;
  final double stroke;

  static const double _grid = 24;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / _grid)
      ..drawPath(
        _pathOf(glyph),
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
      old.glyph != glyph || old.color != color || old.stroke != stroke;
}

Path _pathOf(PulsoGlyph glyph) => switch (glyph) {
      PulsoGlyph.sand => _sand(),
      PulsoGlyph.net => _net(),
      PulsoGlyph.light => _light(),
      PulsoGlyph.service => _service(),
      PulsoGlyph.locker => _locker(),
      PulsoGlyph.water => _water(),
      PulsoGlyph.parking => _parking(),
      PulsoGlyph.pencil => _pencil(),
      PulsoGlyph.back => _lines(const [
          [(19.5, 12), (5, 12)],
          [(11, 5.5), (4.5, 12), (11, 18.5)],
        ]),
      PulsoGlyph.check => _line(const [(5, 12.5), (10, 17.5), (19, 7.5)]),
    };

typedef _Point = (double, double);

Path _line(List<_Point> points, [Path? into]) {
  final path = (into ?? Path())..moveTo(points.first.$1, points.first.$2);
  for (final (x, y) in points.skip(1)) {
    path.lineTo(x, y);
  }
  return path;
}

Path _lines(List<List<_Point>> lines, [Path? into]) {
  final path = into ?? Path();
  for (final line in lines) {
    _line(line, path);
  }
  return path;
}

/// Pontos: traço quase nulo que a ponta redonda transforma em bolinha.
Path _dots(Path path, List<_Point> points) => _lines(
      [
        for (final (x, y) in points) [(x, y), (x + 0.01, y)],
      ],
      path,
    );

Path _sand() => _dots(
      _line(const [(3, 19.5), (21, 19.5)])
        ..moveTo(4.5, 19.5)
        ..cubicTo(6.5, 14, 9.5, 11, 12, 11)
        ..cubicTo(14.5, 11, 17.5, 14, 19.5, 19.5),
      const [(7, 7.5), (12, 6), (17, 7.5), (9.5, 3.5), (14.5, 3.5)],
    );

Path _net() => _lines(const [
      [(4, 4), (4, 20)],
      [(20, 4), (20, 20)],
      [(4, 6), (20, 6)],
      [(4, 9.5), (20, 9.5)],
      [(4, 13), (20, 13)],
      [(8, 6), (8, 13)],
      [(12, 6), (12, 13)],
      [(16, 6), (16, 13)],
    ]);

Path _light() => _lines(const [
      [(9, 18), (15, 18)],
      [(10, 21), (14, 21)],
    ])
      ..moveTo(8.5, 15)
      ..cubicTo(6.5, 13.8, 5.5, 12, 5.5, 9.5)
      ..arcToPoint(const Offset(18.5, 9.5), radius: const Radius.circular(6.5))
      ..cubicTo(18.5, 12, 17.5, 13.8, 15.5, 15)
      ..close();

Path _service() => _line(const [(4, 13), (4, 12)])
  ..arcToPoint(const Offset(20, 12), radius: const Radius.circular(8))
  ..lineTo(20, 13)
  ..addRRect(
    RRect.fromLTRBAndCorners(
      4,
      13,
      7,
      18,
      bottomLeft: const Radius.circular(1.5),
    ),
  )
  ..addRRect(
    RRect.fromLTRBAndCorners(
      17,
      13,
      20,
      18,
      bottomRight: const Radius.circular(1.5),
    ),
  )
  ..moveTo(19, 18)
  ..cubicTo(18.5, 20, 16.5, 21, 14, 21);

Path _locker() => Path()
  ..moveTo(12, 8.5)
  ..lineTo(12, 7.5)
  ..cubicTo(12, 6.8, 14, 6.3, 14, 4.8)
  ..arcToPoint(
    const Offset(10, 4.8),
    radius: const Radius.circular(2),
    clockwise: false,
  )
  ..moveTo(12, 8.5)
  ..lineTo(20.5, 14.5)
  ..cubicTo(21.5, 15.3, 21, 17, 19.5, 17)
  ..lineTo(4.5, 17)
  ..cubicTo(3, 17, 2.5, 15.3, 3.5, 14.5)
  ..close();

Path _water() => Path()
  ..moveTo(12, 3.5)
  ..cubicTo(15, 7, 18, 10.5, 18, 14.5)
  ..arcToPoint(const Offset(6, 14.5), radius: const Radius.circular(6))
  ..cubicTo(6, 10.5, 9, 7, 12, 3.5)
  ..close()
  ..moveTo(9.5, 15)
  ..arcToPoint(
    const Offset(12, 17.5),
    radius: const Radius.circular(2.5),
    clockwise: false,
  );

Path _parking() => _dots(
      _lines(
        const [
          [(4, 13), (20, 13)],
          [(6.5, 17), (6.5, 19)],
          [(17.5, 17), (17.5, 19)],
        ],
        _line(const [(4, 17), (4, 13), (6, 7.5)])
          ..arcToPoint(const Offset(8, 6), radius: const Radius.circular(2))
          ..lineTo(16, 6)
          ..arcToPoint(
            const Offset(18, 7.5),
            radius: const Radius.circular(2),
          )
          ..lineTo(20, 13)
          ..lineTo(20, 17)
          ..close(),
      ),
      const [(7.5, 15.1), (16.5, 15.1)],
    );

Path _pencil() => _line(const [(4, 20), (5, 15.5), (16, 4.5)])
  ..arcToPoint(const Offset(19.5, 8), radius: const Radius.circular(2))
  ..lineTo(8.5, 19)
  ..close()
  ..moveTo(14, 6.5)
  ..lineTo(17.5, 10);
