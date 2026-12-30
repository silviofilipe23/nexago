import 'package:flutter/material.dart';

import '../../../domain/class_wallet.dart';

/// Os ícones de linha do desenho "Carteira", na grade de 24.
enum WalletGlyph {
  ring,
  check,
  minus,
  hourglass,
  pin,
  dot,
  enter,
  plus,
  swap,
  filter,
  back,
  returnTo,
  all,
  pile,
}

WalletGlyph walletPhaseGlyph(WalletPhase phase) => switch (phase) {
  WalletPhase.checkIn => WalletGlyph.enter,
  WalletPhase.checkedIn || WalletPhase.going => WalletGlyph.check,
  WalletPhase.awaiting => WalletGlyph.ring,
  WalletPhase.notGoing => WalletGlyph.minus,
  WalletPhase.waiting => WalletGlyph.hourglass,
  WalletPhase.settled => WalletGlyph.dot,
};

class WalletIcon extends StatelessWidget {
  const WalletIcon(
    this.glyph, {
    super.key,
    required this.size,
    required this.color,
    this.stroke = 2.6,
  });

  final WalletGlyph glyph;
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

  final WalletGlyph glyph;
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

Path _path(WalletGlyph glyph) => switch (glyph) {
  WalletGlyph.ring => _circle(8),
  WalletGlyph.dot => _circle(3.5),
  WalletGlyph.check => _lines(const [
    [Offset(5, 12.5), Offset(9.5, 17), Offset(19, 7.5)],
  ]),
  WalletGlyph.minus => _lines(const [
    [Offset(5, 12), Offset(19, 12)],
  ]),
  WalletGlyph.plus => _lines(const [
    [Offset(5, 12), Offset(19, 12)],
    [Offset(12, 5), Offset(12, 19)],
  ]),
  WalletGlyph.hourglass =>
    _lines(const [
        [Offset(7, 3), Offset(17, 3)],
        [Offset(7, 21), Offset(17, 21)],
      ])
      ..moveTo(8, 3)
      ..cubicTo(8, 8, 16, 9, 16, 12)
      ..cubicTo(16, 15, 8, 16, 8, 21)
      ..moveTo(16, 3)
      ..cubicTo(16, 8, 8, 9, 8, 12)
      ..cubicTo(8, 15, 16, 16, 16, 21),
  WalletGlyph.pin =>
    Path()
      ..moveTo(12, 21)
      ..cubicTo(12, 21, 19, 14.8, 19, 10)
      ..arcToPoint(
        const Offset(5, 10),
        radius: const Radius.circular(7),
        clockwise: false,
      )
      ..cubicTo(5, 14.8, 12, 21, 12, 21)
      ..close()
      ..addOval(Rect.fromCircle(center: const Offset(12, 10), radius: 1)),
  WalletGlyph.enter => _lines(const [
    [Offset(4, 12), Offset(15, 12)],
    [Offset(11, 8), Offset(15, 12), Offset(11, 16)],
    [Offset(14, 4), Offset(19, 4), Offset(19, 20), Offset(14, 20)],
  ]),
  WalletGlyph.swap => _lines(const [
    [Offset(4, 9), Offset(19, 9), Offset(15, 5)],
    [Offset(20, 15), Offset(5, 15), Offset(9, 19)],
  ]),
  WalletGlyph.filter => _lines(const [
    [Offset(4, 7), Offset(20, 7)],
    [Offset(7, 12), Offset(17, 12)],
    [Offset(10, 17), Offset(14, 17)],
  ]),
  WalletGlyph.back => _lines(const [
    [Offset(20, 12), Offset(4, 12)],
    [Offset(10, 6), Offset(4, 12), Offset(10, 18)],
  ]),
  WalletGlyph.returnTo =>
    _lines(const [
        [Offset(9, 14), Offset(4, 9), Offset(9, 4)],
      ])
      ..moveTo(4, 9)
      ..lineTo(14, 9)
      ..arcToPoint(const Offset(14, 21), radius: const Radius.circular(6))
      ..lineTo(11, 21),
  WalletGlyph.all => _lines(const [
    [Offset(4, 5), Offset(20, 5)],
    [Offset(4, 10), Offset(20, 10)],
    [Offset(4, 15), Offset(20, 15)],
    [Offset(4, 20), Offset(20, 20)],
  ]),
  WalletGlyph.pile => _lines(const [
    [Offset(7, 4), Offset(17, 4)],
    [Offset(5, 8), Offset(19, 8)],
  ])..addRect(const Rect.fromLTRB(4, 12, 20, 20)),
};

Path _circle(double radius) =>
    Path()
      ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: radius));

Path _lines(List<List<Offset>> lines) {
  final path = Path();
  for (final points in lines) {
    path.addPolygon(points, false);
  }
  return path;
}
