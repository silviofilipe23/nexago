import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import 'ranking_palette.dart';

/// O sólido de um degrau: tampo em trapézio, sombra do disco e face.
class RankingStepBlock extends StatelessWidget {
  const RankingStepBlock({
    super.key,
    required this.place,
    required this.top,
    required this.face,
    this.discShadow = true,
    this.faceEnd = 1,
  });

  RankingStepBlock.medal({super.key, required this.place})
    : top = RankingPalette.medal(place).top,
      face = RankingPalette.medal(place).face,
      discShadow = true,
      faceEnd = 1;

  const RankingStepBlock.vacant({super.key, required this.place})
    : top = RankingPalette.vacantTop,
      face = RankingPalette.vacantFace,
      discShadow = false,
      faceEnd = 0.78;

  /// Altura do tampo.
  static const double lid = 18;

  final int place;
  final Color top;
  final (Color, Color) face;
  final bool discShadow;

  /// Em que ponto da face o gradiente termina.
  final double faceEnd;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.infinite,
    painter: _BlockPainter(
      place: place,
      top: top,
      face: face,
      discShadow: discShadow,
      faceEnd: faceEnd,
    ),
  );
}

class _BlockPainter extends CustomPainter {
  const _BlockPainter({
    required this.place,
    required this.top,
    required this.face,
    required this.discShadow,
    required this.faceEnd,
  });

  final int place;
  final Color top;
  final (Color, Color) face;
  final bool discShadow;
  final double faceEnd;

  /// Fresta entre um degrau e outro.
  static const double _seam = 1;
  static const double _centerCut = 12;
  static const double _sideCut = 16;
  static const double _shadowInset = 0.18;
  static const double _shadowTop = 6;
  static const double _shadowHeight = 8;
  static const double _shadowBlur = 3;
  static const double _shadowAlpha = 0.6;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Rect.fromLTRB(_seam, 0, size.width - _seam, size.height);
    _paintLid(canvas, box);
    if (discShadow) _paintShadow(canvas, box);
    _paintFace(canvas, box);
  }

  /// Os laterais só são cortados do lado de fora: a perspectiva vem do meio.
  void _paintLid(Canvas canvas, Rect box) {
    final (left, right) = switch (place) {
      1 => (_centerCut, _centerCut),
      2 => (_sideCut, 0.0),
      _ => (0.0, _sideCut),
    };
    canvas.drawPath(
      Path()
        ..moveTo(box.left + left, 0)
        ..lineTo(box.right - right, 0)
        ..lineTo(box.right, RankingStepBlock.lid)
        ..lineTo(box.left, RankingStepBlock.lid)
        ..close(),
      Paint()..color = top,
    );
  }

  void _paintShadow(Canvas canvas, Rect box) {
    final inset = box.width * _shadowInset;
    canvas.drawRRect(
      RRect.fromLTRBR(
        box.left + inset,
        _shadowTop,
        box.right - inset,
        _shadowTop + _shadowHeight,
        const Radius.circular(_shadowHeight / 2),
      ),
      Paint()
        ..color = RankingPalette.ground.withValues(alpha: _shadowAlpha)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, _shadowBlur),
    );
  }

  void _paintFace(Canvas canvas, Rect box) {
    if (box.height <= RankingStepBlock.lid) return;
    final rect = Rect.fromLTRB(
      box.left,
      RankingStepBlock.lid,
      box.right,
      box.bottom,
    );
    final (from, to) = face;
    canvas
      ..drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [0, faceEnd],
            colors: [from, to],
          ).createShader(rect),
      )
      ..drawRect(
        Rect.fromLTWH(rect.left, rect.top, rect.width, 1),
        Paint()..color = RankingPalette.edge,
      );
  }

  @override
  bool shouldRepaint(_BlockPainter old) =>
      old.place != place ||
      old.top != top ||
      old.face != face ||
      old.discShadow != discShadow ||
      old.faceEnd != faceEnd;
}

/// Disco tracejado de um lugar ainda sem dono.
class RankingVacantDisc extends StatelessWidget {
  const RankingVacantDisc({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _DashedDiscPainter());
}

class _DashedDiscPainter extends CustomPainter {
  const _DashedDiscPainter();

  static const double _stroke = 2;

  /// Traço e intervalo somados, em pontos ao longo da borda.
  static const double _dashPitch = 7;
  static const double _dashShare = 0.6;
  static const double _fillAlpha = 0.4;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final ring = Rect.fromCircle(center: center, radius: radius - _stroke / 2);
    final dashes = math.max(1, (2 * math.pi * radius / _dashPitch).round());
    final step = 2 * math.pi / dashes;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..color = RankingPalette.vacantRing;
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = RankingPalette.ground.withValues(alpha: _fillAlpha),
    );
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(ring, i * step, step * _dashShare, false, line);
    }
  }

  @override
  bool shouldRepaint(_DashedDiscPainter oldDelegate) => false;
}

/// "2º" grande e apagado na face de um degrau vago.
class RankingVacantNumeral extends StatelessWidget {
  const RankingVacantNumeral({
    super.key,
    required this.place,
    required this.scale,
  });

  final int place;

  /// Proporção do palco: em tela baixa o numeral encolhe junto.
  final double scale;

  static const double _size = 44;

  /// Altura da linha no palco cheio.
  static const double lineHeight = 52;
  static const double _leading = lineHeight / _size;
  static const double _ordinalShare = 0.5;
  static const double _ordinalLift = 0.19;

  @override
  Widget build(BuildContext context) {
    final size = _size * scale;
    return Text.rich(
      TextSpan(
        text: '$place',
        children: [
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: Transform.translate(
              offset: Offset(0, -size * _ordinalLift),
              child: Text('º', style: _style(size * _ordinalShare)),
            ),
          ),
        ],
      ),
      textAlign: TextAlign.center,
      textScaler: TextScaler.noScaling,
      style: _style(size, letterSpacing: -2),
    );
  }

  TextStyle _style(double size, {double letterSpacing = 0}) =>
      AppTypography.soraRegular(
        fontSize: size,
        fontWeight: FontWeight.w800,
        color: RankingPalette.vacantInk,
        height: _leading,
        letterSpacing: letterSpacing,
      );
}
