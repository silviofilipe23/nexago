import 'package:flutter/material.dart';

import '../../../domain/registration_credential/credential_front.dart';
import 'credential_path.dart';

/// Os ícones de linha da credencial, na grade de 24.
class CredentialIcon extends StatelessWidget {
  const CredentialIcon(
    this.glyph, {
    super.key,
    required this.size,
    required this.color,
    this.stroke = 1.9,
  });

  final CredentialGlyph glyph;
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

  final CredentialGlyph glyph;
  final Color color;
  final double stroke;

  static const double _grid = 24;
  static final Map<CredentialGlyph, Path> _cache = {};

  @override
  void paint(Canvas canvas, Size size) => canvas
    ..save()
    ..scale(size.width / _grid)
    ..drawPath(
      _cache.putIfAbsent(glyph, () => credentialPath(_data(glyph))),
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

String _data(CredentialGlyph glyph) => switch (glyph) {
  CredentialGlyph.check => 'M5 12.5L10 17.5L19.5 7',
  CredentialGlyph.clock =>
    'M12 3.5a8.5 8.5 0 1 0 0 17a8.5 8.5 0 0 0 0 -17z M12 8v4.5l3 2',
  CredentialGlyph.close => 'M6 6l12 12M18 6L6 18',
  CredentialGlyph.plus => 'M12 5v14M5 12h14',
  CredentialGlyph.minus => 'M5 12h14',
  CredentialGlyph.route => 'M20.5 3.5L3.5 10.5L11 13L13.5 20.5z',
  CredentialGlyph.calendar =>
    'M7 3.5v3M17 3.5v3M4 9.5h16M5.5 5h13A1.5 1.5 0 0 1 20 6.5v12'
        'a1.5 1.5 0 0 1 -1.5 1.5h-13A1.5 1.5 0 0 1 4 18.5v-12'
        'A1.5 1.5 0 0 1 5.5 5zM12 12v5M9.5 14.5h5',
  CredentialGlyph.share => 'M12 15V3.5M8 7l4 -3.5L16 7M6 11H5v9h14v-9h-1',
  CredentialGlyph.bracket => 'M4 5h5v5h5M4 15h5v-5M14 10h6M9 19H4M14 10v9H9',
  CredentialGlyph.chat => 'M4 20l1.3 -4A8 8 0 1 1 8.2 18.8z',
  CredentialGlyph.shirt =>
    'M8.5 4c1 2 6 2 7 0L20 6.5l2 4 -3.5 1.5L18 11v9H6v-9l-.5 1L2 10.5l2 -4z',
  CredentialGlyph.swap =>
    'M4 8h13M13.5 4.5L17 8l-3.5 3.5M20 16H7M10.5 12.5L7 16l3.5 3.5',
  CredentialGlyph.leave =>
    'M12 3.5a8.5 8.5 0 1 0 0 17a8.5 8.5 0 0 0 0 -17zM9 9l6 6M15 9l-6 6',
  CredentialGlyph.flip =>
    'M8.5 15.6C5.2 15 3 13.6 3 12c0 -2.3 4 -4.2 9 -4.2c5 0 9 1.9 9 4.2'
        'c0 1.9 -2.7 3.5 -6.5 4M17.3 12.8L14.3 16l3.2 2.8',
  CredentialGlyph.trophy =>
    'M8 4h8v5a4 4 0 0 1 -8 0zM8 6H4.5c0 3 1.3 4.6 3.8 5'
        'M16 6h3.5c0 3 -1.3 4.6 -3.8 5M12 13v4M8.5 20h7M10 17h4',
  CredentialGlyph.wallet =>
    'M4 7.5h15A1.5 1.5 0 0 1 20.5 9v9a1.5 1.5 0 0 1 -1.5 1.5H5'
        'A1.5 1.5 0 0 1 3.5 18V6.5A2 2 0 0 1 5.5 4.5H17M16 13.5h.5',
  CredentialGlyph.pencil => 'M4 20l1 -4.5L16.5 4a2.1 2.1 0 0 1 3 3L8 18.5z',
  CredentialGlyph.back => 'M20 12H4.5M11 5.5L4.5 12L11 18.5',
};
