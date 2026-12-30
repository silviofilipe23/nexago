import 'package:flutter/material.dart';

import 'wallet_look.dart';

/// Os ícones que só a carteira usa, na grade de 24.
enum WalletGlyph { card, copy, star }

class WalletIcon extends StatelessWidget {
  const WalletIcon(
    this.glyph, {
    super.key,
    required this.size,
    required this.color,
    this.stroke = 2,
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

  static Path _path(WalletGlyph glyph) => switch (glyph) {
    WalletGlyph.card =>
      Path()
        ..addRRect(RRect.fromLTRBR(2.5, 5, 21.5, 19, const Radius.circular(3)))
        ..moveTo(2.5, 10)
        ..lineTo(21.5, 10),
    WalletGlyph.copy =>
      Path()
        ..addRRect(
          RRect.fromLTRBR(8.5, 8.5, 20.5, 20.5, const Radius.circular(3)),
        )
        ..moveTo(15.5, 8.5)
        ..lineTo(15.5, 6.5)
        ..arcToPoint(
          const Offset(12.5, 3.5),
          radius: const Radius.circular(3),
          clockwise: false,
        )
        ..lineTo(6.5, 3.5)
        ..arcToPoint(
          const Offset(3.5, 6.5),
          radius: const Radius.circular(3),
          clockwise: false,
        )
        ..lineTo(3.5, 12.5)
        ..arcToPoint(
          const Offset(6.5, 15.5),
          radius: const Radius.circular(3),
          clockwise: false,
        )
        ..lineTo(8.5, 15.5),
    WalletGlyph.star =>
      Path()..addPolygon(const [
        Offset(12, 3.2),
        Offset(14.7, 8.9),
        Offset(20.9, 9.7),
        Offset(16.3, 14),
        Offset(17.5, 20.2),
        Offset(12, 17.1),
        Offset(6.5, 20.2),
        Offset(7.7, 14),
        Offset(3.1, 9.7),
        Offset(9.3, 8.9),
      ], true),
  };

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.color != color || old.stroke != stroke;
}

/// A marca do Pix.
class WalletPixMark extends StatelessWidget {
  const WalletPixMark({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _PixPainter());
}

class _PixPainter extends CustomPainter {
  const _PixPainter();

  static const double _grid = 24;

  @override
  void paint(Canvas canvas, Size size) => canvas
    ..save()
    ..scale(size.width / _grid)
    ..drawPath(_mark, Paint()..color = WalletLook.pix)
    ..restore();

  static const _wide = Radius.circular(3.646);
  static const _soft = Radius.circular(3.505);
  static const _core = Radius.circular(0.684);
  static const _side = Radius.circular(2.483);
  static const _heart = Radius.circular(1.75);

  static final Path _mark = Path()
    // o bico de baixo
    ..moveTo(5.283, 18.36)
    ..arcToPoint(const Offset(7.776, 17.328), radius: _soft, clockwise: false)
    ..lineTo(11.376, 13.728)
    ..arcToPoint(const Offset(12.322, 13.728), radius: _core)
    ..lineTo(15.935, 17.341)
    ..arcToPoint(const Offset(18.428, 18.373), radius: _soft, clockwise: false)
    ..lineTo(19.138, 18.373)
    ..lineTo(14.578, 22.933)
    ..arcToPoint(const Offset(9.422, 22.933), radius: _wide)
    ..lineTo(4.85, 18.36)
    ..close()
    // o bico de cima
    ..moveTo(18.428, 5.627)
    ..arcToPoint(const Offset(15.935, 6.659), radius: _soft, clockwise: false)
    ..lineTo(12.322, 10.273)
    ..arcToPoint(const Offset(11.376, 10.273), radius: _core)
    ..lineTo(7.776, 6.673)
    ..arcToPoint(const Offset(5.283, 5.64), radius: _soft, clockwise: false)
    ..lineTo(4.849, 5.64)
    ..lineTo(9.422, 1.068)
    ..arcToPoint(const Offset(14.578, 1.068), radius: _wide)
    ..lineTo(19.137, 5.627)
    ..close()
    // o miolo, de lado a lado
    ..moveTo(1.068, 9.422)
    ..lineTo(3.79, 6.699)
    ..lineTo(5.282, 6.699)
    ..arcToPoint(const Offset(7.026, 7.421), radius: _side)
    ..lineTo(10.626, 11.021)
    ..arcToPoint(const Offset(13.069, 11.021), radius: _heart, clockwise: false)
    ..lineTo(16.683, 7.408)
    ..arcToPoint(const Offset(18.427, 6.685), radius: _side)
    ..lineTo(20.194, 6.685)
    ..lineTo(22.931, 9.422)
    ..arcToPoint(const Offset(22.931, 14.578), radius: _wide)
    ..lineTo(20.195, 17.314)
    ..lineTo(18.427, 17.314)
    ..arcToPoint(const Offset(16.683, 16.592), radius: _side)
    ..lineTo(13.07, 12.979)
    ..arcToPoint(const Offset(10.626, 12.979), radius: _heart, clockwise: false)
    ..lineTo(7.026, 16.579)
    ..arcToPoint(const Offset(5.282, 17.301), radius: _side)
    ..lineTo(3.791, 17.301)
    ..lineTo(1.068, 14.578)
    ..arcToPoint(const Offset(1.068, 9.422), radius: _wide)
    ..close();

  @override
  bool shouldRepaint(_PixPainter old) => false;
}
