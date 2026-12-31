import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'credential_look.dart';
import 'credential_path.dart';

/// A camisa de costas, com o short quando a categoria pede.
class CredentialShirt extends StatelessWidget {
  const CredentialShirt({
    super.key,
    required this.width,
    required this.label,
    this.hasShorts = true,
    this.isEmpty = false,
    this.isMuted = false,
    this.name = '',
    this.number = '',
  });

  final double width;

  /// Lido no lugar do desenho.
  final String label;
  final bool hasShorts;

  /// Ainda não escolhido: só o contorno tracejado, com "?".
  final bool isEmpty;

  /// A de outra pessoa, mais clara.
  final bool isMuted;
  final String name;
  final String number;

  /// Altura para cada unidade de largura.
  static double ratio({required bool hasShorts}) =>
      (hasShorts ? _ShirtPainter.fullGrid : _ShirtPainter.topGrid) /
      _ShirtPainter.grid;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: label,
    child: CustomPaint(
      size: Size(width, width * ratio(hasShorts: hasShorts)),
      painter: _ShirtPainter(
        cloth: isEmpty
            ? _Cloth.empty
            : isMuted
            ? _Cloth.muted
            : _Cloth.dark,
        hasShorts: hasShorts,
        name: isEmpty ? '' : name.trim().toUpperCase(),
        number: isEmpty ? '?' : number,
      ),
    ),
  );
}

enum _Cloth {
  dark(Color(0xFF232328), Color(0xFF3A3A42), Color(0xFF8E8E99), Colors.white),
  muted(Color(0xFF5A5A64), Color(0xFF73737E), Color(0xFFB9B9C2), Colors.white),
  empty(
    Color(0xFFF6F6F9),
    Color(0xFFECECF1),
    Color(0xFFC4C4CC),
    CredentialLook.inkFaint,
  );

  const _Cloth(this.shirt, this.shorts, this.collar, this.ink);

  final Color shirt;
  final Color shorts;
  final Color collar;
  final Color ink;
}

class _ShirtPainter extends CustomPainter {
  const _ShirtPainter({
    required this.cloth,
    required this.hasShorts,
    required this.name,
    required this.number,
  });

  final _Cloth cloth;
  final bool hasShorts;
  final String name;
  final String number;

  /// A grade do desenho: 200 de largura, e a altura com e sem short.
  static const double grid = 200;
  static const double fullGrid = 250;
  static const double topGrid = 196;

  static const double _nameBaseline = 66;
  static const double _nameSize = 25;
  static const double _nameWidth = 190;
  static const double _nameLimit = 146;
  static const double _numberBaseline = 146;
  static const double _numberSize = 78;

  static const Offset _shadowShift = Offset(0, 10);
  static const double _shadowBlur = 5;
  static const Color _shadow = Color(0x4D131316);
  static const Color _crease = Color(0x1AFFFFFF);
  static const Color _outline = Color(0xFF777782);

  static final Path _shorts = credentialPath(
    'M58 160H142L150 240Q128 246 106 242L100 200L94 242Q72 246 50 240Z',
  );
  static final Path _shirt = credentialPath(
    'M70 12C78 27 122 27 130 12L164 25L194 70L165 90L153 76L155 184'
    'Q100 196 45 184L47 76L35 90L6 70L36 25Z',
  );
  static final Path _collar = credentialPath(
    'M70 12C78 27 122 27 130 12L124 9C116 19 84 19 76 9Z',
  );
  static final Path _creases = credentialPath(
    'M47 76L52 118M153 76L148 118M62 186Q74 150 58 132',
  );
  static final Path _shortsDashes = _dashed(_shorts);
  static final Path _shirtDashes = _dashed(_shirt);

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.height / (hasShorts ? fullGrid : topGrid);
    canvas
      ..save()
      ..translate((size.width - grid * scale) / 2, 0)
      ..scale(scale);
    if (cloth != _Cloth.empty) _drawShadow(canvas, scale);
    if (hasShorts) _drawPiece(canvas, _shorts, _shortsDashes, cloth.shorts);
    _drawPiece(canvas, _shirt, _shirtDashes, cloth.shirt);
    canvas.drawPath(_collar, Paint()..color = cloth.collar);
    if (cloth != _Cloth.empty) {
      canvas.drawPath(
        _creases,
        Paint()
          ..color = _crease
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
    }
    final nameSize = math.min(_nameSize, _nameWidth / math.max(1, name.length));
    _drawText(canvas, name, nameSize, 1, const Offset(100, _nameBaseline));
    _drawText(
      canvas,
      number,
      _numberSize,
      -4,
      const Offset(99, _numberBaseline),
    );
    canvas.restore();
  }

  void _drawShadow(Canvas canvas, double scale) {
    final silhouette = hasShorts
        ? Path.combine(PathOperation.union, _shirt, _shorts)
        : _shirt;
    canvas.drawPath(
      silhouette.shift(_shadowShift / scale),
      Paint()
        ..color = _shadow
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, _shadowBlur / scale),
    );
  }

  void _drawPiece(Canvas canvas, Path piece, Path dashes, Color color) {
    canvas.drawPath(piece, Paint()..color = color);
    if (cloth != _Cloth.empty) return;
    canvas.drawPath(
      dashes,
      Paint()
        ..color = _outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  /// Centrado em [at], que está na linha de base.
  void _drawText(
    Canvas canvas,
    String text,
    double px,
    double spacing,
    Offset at,
  ) {
    if (text.isEmpty) return;
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: CredentialLook.sora(
          px,
          weight: FontWeight.w800,
          color: cloth.ink,
          spacing: spacing,
          line: px,
          // Desenhado na grade: não passa pela escala de texto do app.
        ).copyWith(fontSize: px),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final fit = math.min(1.0, _nameLimit / painter.width);
    final baseline = painter.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(fit);
    painter.paint(canvas, Offset(-painter.width / 2, -baseline));
    canvas.restore();
    painter.dispose();
  }

  static Path _dashed(Path source) {
    const dash = 7.0;
    const gap = 6.0;
    final dashes = Path();
    for (final metric in source.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += dash + gap) {
        dashes.addPath(metric.extractPath(at, at + dash), Offset.zero);
      }
    }
    return dashes;
  }

  @override
  bool shouldRepaint(_ShirtPainter old) =>
      old.cloth != cloth ||
      old.hasShorts != hasShorts ||
      old.name != name ||
      old.number != number;
}
