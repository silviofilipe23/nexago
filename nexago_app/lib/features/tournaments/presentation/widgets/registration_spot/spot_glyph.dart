import 'package:flutter/material.dart';

/// Os ícones de linha do desenho "Vaga", na grade de 24.
enum SpotGlyph {
  back,
  forward,
  chevron,
  plus,
  check,
  lock,
  bookmark,
  alert,
  close,
  search,
  send,
  link,
  swap,

  /// Troca entre pessoas, do tamanho dos outros traços.
  exchange,
  up,
  info,
  bell,

  /// Ninguém é avisado ainda.
  bellOff,
  undo,
  leave,
  ticket,
  share,
  person,
  turn,
  shield,
  receipt,
  flag,
}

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
  SpotGlyph.close => _lines(const [
    [Offset(5, 5), Offset(19, 19)],
    [Offset(19, 5), Offset(5, 19)],
  ]),
  SpotGlyph.search => _lines(const [
    [Offset(15.7, 15.7), Offset(20.5, 20.5)],
  ])..addOval(Rect.fromCircle(center: const Offset(10.5, 10.5), radius: 6.8)),
  SpotGlyph.send => _lines(const [
    [Offset(20.5, 3.5), Offset(10, 14)],
    [
      Offset(20.5, 3.5),
      Offset(14, 20.5),
      Offset(10, 14),
      Offset(3.5, 10),
      Offset(20.5, 3.5),
    ],
  ]),
  SpotGlyph.link => _link(),
  SpotGlyph.swap => _lines(const [
    [Offset(6.5, 9.5), Offset(16.5, 9.5)],
    [Offset(14, 6.8), Offset(16.7, 9.5), Offset(14, 12.2)],
    [Offset(17.5, 14.8), Offset(7.5, 14.8)],
    [Offset(10, 12.2), Offset(7.3, 14.8), Offset(10, 17.5)],
  ]),
  SpotGlyph.exchange => _lines(const [
    [Offset(4, 8.5), Offset(19.5, 8.5)],
    [Offset(15.5, 4.5), Offset(19.5, 8.5), Offset(15.5, 12.5)],
    [Offset(20, 15.5), Offset(4.5, 15.5)],
    [Offset(8.5, 11.5), Offset(4.5, 15.5), Offset(8.5, 19.5)],
  ]),
  SpotGlyph.up => _lines(const [
    [Offset(12, 18), Offset(12, 6.5)],
    [Offset(7, 11.5), Offset(12, 6.5), Offset(17, 11.5)],
  ]),
  SpotGlyph.info => _lines(const [
    [Offset(12, 11), Offset(12, 16.5)],
    [Offset(12, 7.6), Offset(12, 7.7)],
  ])..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 9)),
  SpotGlyph.bell =>
    Path()
      ..moveTo(6, 10.5)
      ..arcToPoint(const Offset(18, 10.5), radius: const Radius.circular(6))
      ..cubicTo(18, 15.5, 20, 17, 20, 17)
      ..lineTo(4, 17)
      ..cubicTo(4, 17, 6, 15.5, 6, 10.5)
      ..close()
      ..moveTo(10, 20.2)
      ..arcToPoint(
        const Offset(14, 20.2),
        radius: const Radius.circular(2.3),
        clockwise: false,
      ),
  SpotGlyph.bellOff =>
    _lines(const [
        [Offset(4, 4), Offset(20, 20)],
      ])
      ..moveTo(9, 5.3)
      ..arcToPoint(const Offset(18, 10.5), radius: const Radius.circular(6))
      ..cubicTo(18, 12.5, 18.3, 14, 18.8, 15)
      ..moveTo(6.3, 8.5)
      ..cubicTo(6.1, 9.1, 6, 9.8, 6, 10.5)
      ..cubicTo(6, 15.5, 4, 17, 4, 17)
      ..lineTo(16.5, 17)
      ..moveTo(10, 20.2)
      ..arcToPoint(
        const Offset(14, 20.2),
        radius: const Radius.circular(2.3),
        clockwise: false,
      ),
  SpotGlyph.undo =>
    _lines(const [
        [Offset(9, 5), Offset(4, 10), Offset(9, 15)],
      ])
      ..moveTo(4.5, 10)
      ..lineTo(14, 10)
      ..arcToPoint(const Offset(14, 21), radius: const Radius.circular(5.5))
      ..lineTo(11, 21),
  SpotGlyph.leave => _lines(const [
    [Offset(13.5, 4), Offset(5.5, 4), Offset(5.5, 20), Offset(13.5, 20)],
    [Offset(10, 12), Offset(20.5, 12)],
    [Offset(16.5, 8), Offset(20.5, 12), Offset(16.5, 16)],
  ]),
  SpotGlyph.ticket => _ticket(),
  SpotGlyph.share => _lines(const [
    [Offset(12, 15), Offset(12, 3.5)],
    [Offset(7.5, 7.5), Offset(12, 3), Offset(16.5, 7.5)],
    [
      Offset(7, 11.5),
      Offset(5, 11.5),
      Offset(5, 20.5),
      Offset(19, 20.5),
      Offset(19, 11.5),
      Offset(17, 11.5),
    ],
  ]),
  SpotGlyph.person =>
    Path()
      ..addOval(Rect.fromCircle(center: const Offset(12, 8), radius: 4))
      ..moveTo(4.5, 20.5)
      ..cubicTo(5.3, 16.7, 8.2, 14.8, 12, 14.8)
      ..cubicTo(15.8, 14.8, 18.7, 16.7, 19.5, 20.5),
  SpotGlyph.turn => _turn(),
  SpotGlyph.shield =>
    _lines(const [
        [Offset(8.8, 12), Offset(11.2, 14.4), Offset(15.5, 9.8)],
      ])
      ..moveTo(12, 3)
      ..lineTo(19.5, 6)
      ..lineTo(19.5, 11.5)
      ..cubicTo(19.5, 16, 16.5, 19.3, 12, 21)
      ..cubicTo(7.5, 19.3, 4.5, 16, 4.5, 11.5)
      ..lineTo(4.5, 6)
      ..close(),
  SpotGlyph.receipt => _lines(const [
    [
      Offset(5.5, 3.5),
      Offset(18.5, 3.5),
      Offset(18.5, 20.5),
      Offset(15.3, 18.5),
      Offset(12, 20.5),
      Offset(8.7, 18.5),
      Offset(5.5, 20.5),
      Offset(5.5, 3.5),
    ],
    [Offset(9, 8.5), Offset(15, 8.5)],
    [Offset(9, 12.5), Offset(15, 12.5)],
  ]),
  SpotGlyph.flag => _lines(const [
    [Offset(4.5, 20.5), Offset(4.5, 4)],
    [
      Offset(4.5, 5),
      Offset(18.5, 5),
      Offset(15.5, 9.5),
      Offset(18.5, 14),
      Offset(4.5, 14),
    ],
  ]),
};

/// Duas setas em volta: uma no lugar da outra.
Path _turn() {
  const bend = Radius.circular(8);
  return _lines(const [
      [Offset(19, 3.5), Offset(19, 8), Offset(14.5, 8)],
      [Offset(5, 20.5), Offset(5, 16), Offset(9.5, 16)],
    ])
    ..moveTo(4.5, 10)
    ..arcToPoint(const Offset(18.8, 7.5), radius: bend)
    ..moveTo(19.5, 14)
    ..arcToPoint(const Offset(5.2, 16.5), radius: bend);
}

/// O bilhete picotado dos lados, com a marca de conferido.
Path _ticket() {
  const notch = Radius.circular(2.2);
  return _lines(const [
      [Offset(9.5, 12.2), Offset(11.3, 14), Offset(14.8, 10.5)],
    ])
    ..moveTo(3.5, 7)
    ..lineTo(20.5, 7)
    ..lineTo(20.5, 10)
    ..arcToPoint(const Offset(20.5, 14.4), radius: notch, clockwise: false)
    ..lineTo(20.5, 17.4)
    ..lineTo(3.5, 17.4)
    ..lineTo(3.5, 14.4)
    ..arcToPoint(const Offset(3.5, 10), radius: notch, clockwise: false)
    ..close();
}

/// Dois elos: o de baixo é o de cima girado meia volta.
Path _link() {
  const bend = Radius.circular(4);
  Path half(Offset Function(double x, double y) at) {
    Offset p(double x, double y) => at(x, y);
    final start = p(10, 14.2);
    final shoulder = p(19.3, 10.6);
    final end = p(12.3, 6.2);
    return Path()
      ..moveTo(start.dx, start.dy)
      ..arcToPoint(p(15.7, 14.2), radius: bend, clockwise: false)
      ..lineTo(shoulder.dx, shoulder.dy)
      ..arcToPoint(p(13.6, 4.9), radius: bend, clockwise: false)
      ..lineTo(end.dx, end.dy);
  }

  return half(Offset.new)
    ..addPath(half((x, y) => Offset(24 - x, 24 - y)), Offset.zero);
}

Path _lines(List<List<Offset>> lines) {
  final path = Path();
  for (final points in lines) {
    path.addPolygon(points, false);
  }
  return path;
}
