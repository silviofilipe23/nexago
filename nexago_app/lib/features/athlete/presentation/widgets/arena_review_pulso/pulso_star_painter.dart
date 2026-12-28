import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../../../domain/arena_review_pulso_logic.dart';
import 'pulso_glyph.dart';
import 'pulso_look.dart';

/// Retrato da trilha num instante; a tela anima de um para o outro.
@immutable
class PulsoTrackLook {
  const PulsoTrackLook({
    required this.fills,
    required this.star,
    required this.idleFill,
    required this.idleStroke,
    required this.lensX,
    required this.lensOpacity,
    required this.pressed,
    required this.inset,
    required this.scale,
    required this.bump,
    required this.glow,
    required this.shadow,
  });

  /// Quanto cada estrela está cheia (0 a 1).
  final List<double> fills;
  final Color star;
  final Color idleFill;
  final Color idleStroke;
  final double lensX;
  final double lensOpacity;

  /// Dedo na trilha: a lente incha e a estrela embaixo dela sobe.
  final double pressed;

  /// Folga lateral que junta as estrelas no fim.
  final double inset;
  final double scale;

  /// Quanto a estrela sob a lente cresce.
  final double bump;

  /// Brilho laranja da nota boa.
  final double glow;

  /// Sombra que separa as estrelas da foto quando a trilha some.
  final double shadow;

  static PulsoTrackLook lerp(PulsoTrackLook a, PulsoTrackLook b, double t) {
    // A mola passa de 1: só a posição e o tamanho podem acompanhar.
    final s = t.clamp(0.0, 1.0);
    return PulsoTrackLook(
      fills: [
        for (var i = 0; i < a.fills.length; i++)
          lerpDouble(a.fills[i], b.fills[i], s)!,
      ],
      star: Color.lerp(a.star, b.star, s)!,
      idleFill: Color.lerp(a.idleFill, b.idleFill, s)!,
      idleStroke: Color.lerp(a.idleStroke, b.idleStroke, s)!,
      lensX: lerpDouble(a.lensX, b.lensX, t)!,
      lensOpacity: lerpDouble(a.lensOpacity, b.lensOpacity, s)!,
      pressed: lerpDouble(a.pressed, b.pressed, s)!,
      inset: lerpDouble(a.inset, b.inset, s)!,
      scale: lerpDouble(a.scale, b.scale, t)!,
      bump: lerpDouble(a.bump, b.bump, t)!,
      glow: lerpDouble(a.glow, b.glow, s)!,
      shadow: lerpDouble(a.shadow, b.shadow, s)!,
    );
  }
}

class PulsoTrackTween extends Tween<PulsoTrackLook> {
  PulsoTrackTween({super.end});

  @override
  PulsoTrackLook lerp(double t) => PulsoTrackLook.lerp(begin!, end!, t);
}

/// Pinta o rastro, a lente e as cinco estrelas.
class PulsoTrackPainter extends CustomPainter {
  PulsoTrackPainter({required this.look, required this.invite})
      : super(repaint: invite);

  final PulsoTrackLook look;

  /// Tempo do convite, em ms; `null` depois da primeira nota.
  final Animation<double>? invite;

  static const double _pad = 4;
  static const double _lensMax = 72;
  static const double _lensGrow = 0.14;
  static const double _starSize = 40;
  static const double _grid = 24;
  static const double _stroke = 1.7;
  static const double _lift = 5;
  static const double _invitePulse = 0.16;
  static const double _trailOpacity = 0.34;

  static final Path _starPath = pulsoStarPath();

  /// Em tela estreita a lente encolhe para caber nas pontas da trilha.
  static double _lensWidth(Size size) =>
      math.min(_lensMax, arenaPulsoStarCenter(1, size.width) * 2);

  @override
  void paint(Canvas canvas, Size size) {
    if (look.lensOpacity > 0) {
      _paintTrail(canvas, size);
      _paintLens(
        canvas,
        size,
        center: look.lensX,
        opacity: look.lensOpacity,
        scale: 1 + _lensGrow * look.pressed,
      );
    }
    _paintInviteLens(canvas, size);
    for (var star = 1; star <= arenaPulsoStars; star++) {
      _paintStar(canvas, size, star);
    }
  }

  void _paintInviteLens(Canvas canvas, Size size) {
    final elapsed = invite?.value;
    if (elapsed == null) return;
    final lens = arenaPulsoInviteLens(elapsed);
    if (lens.opacity <= 0) return;
    _paintLens(
      canvas,
      size,
      center: lerpDouble(
        _lensWidth(size) / 2,
        size.width - _lensWidth(size) / 2,
        lens.travel,
      )!,
      opacity: lens.opacity,
    );
  }

  /// Luz que enche a trilha até a lente.
  void _paintTrail(Canvas canvas, Size size) {
    final inner = (Offset.zero & size).deflate(_pad);
    final radius = Radius.circular(inner.height / 2);
    final right = look.lensX + _lensWidth(size) / 2 - _pad / 2;
    final trail = Rect.fromLTRB(
      right - inner.width,
      inner.top,
      right,
      inner.bottom,
    );
    canvas
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(inner, radius))
      ..drawRRect(
        RRect.fromRectAndRadius(trail, radius),
        Paint()
          ..shader = LinearGradient(
            colors: [
              look.star.withValues(alpha: 0),
              look.star.withValues(alpha: _trailOpacity * look.lensOpacity),
            ],
          ).createShader(trail),
      )
      ..restore();
  }

  void _paintLens(
    Canvas canvas,
    Size size, {
    required double center,
    required double opacity,
    double scale = 1,
  }) {
    final rect = Rect.fromCenter(
      center: Offset(center, size.height / 2),
      width: _lensWidth(size) * scale,
      height: (size.height - _pad * 2) * scale,
    );
    final shape = RRect.fromRectAndRadius(
      rect,
      Radius.circular(rect.shortestSide / 2),
    );
    Color white(double alpha) => PulsoLook.white(alpha * opacity);
    LinearGradient down(double top, double bottom) => LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [white(top), white(bottom)],
        );
    canvas
      ..drawRRect(
        shape.shift(const Offset(0, 8)),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.3 * opacity)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 11),
      )
      ..drawRRect(shape, Paint()..shader = down(0.3, 0.1).createShader(rect))
      ..drawRRect(
        shape.deflate(0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..shader = down(0.72, 0.3).createShader(rect),
      );
  }

  void _paintStar(Canvas canvas, Size size, int star) {
    final x = arenaPulsoStarCenter(star, size.width, inset: look.inset);
    final near = arenaPulsoNearness(x, look.lensX) * look.lensOpacity;
    final pulse = invite == null
        ? 0.0
        : arenaPulsoInvitePulse(invite!.value, star) * _invitePulse;
    final scale = look.scale * (1 + look.bump * near) * (1 + pulse);
    final fill = look.fills[star - 1];
    canvas
      ..save()
      ..translate(x, size.height / 2 - _lift * look.pressed * near)
      ..scale(_starSize / _grid * scale)
      ..translate(-_grid / 2, -_grid / 2);
    _paintHalo(canvas, fill);
    canvas
      ..drawPath(
        _starPath,
        Paint()..color = Color.lerp(look.idleFill, look.star, fill)!,
      )
      ..drawPath(
        _starPath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _stroke
          ..strokeJoin = StrokeJoin.round
          ..color = Color.lerp(look.idleStroke, look.star, fill)!,
      )
      ..restore();
  }

  void _paintHalo(Canvas canvas, double fill) {
    if (look.glow * fill > 0) {
      canvas.drawPath(
        _starPath,
        Paint()
          ..color = look.star.withValues(alpha: 0.45 * look.glow * fill)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
    }
    if (look.shadow > 0) {
      canvas.drawPath(
        _starPath.shift(const Offset(0, 1.2)),
        Paint()
          ..color = PulsoLook.shade(0.6 * look.shadow)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
      );
    }
  }

  @override
  bool shouldRepaint(PulsoTrackPainter old) =>
      old.look != look || old.invite != invite;
}

/// Cinco estrelas pequenas, só para lembrar a nota enquanto o atleta escreve.
class PulsoMiniStars extends StatelessWidget {
  const PulsoMiniStars({super.key, required this.rating});

  final int rating;

  static const double _size = 18;
  static const double _gap = 3;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: const Size(
          _size * arenaPulsoStars + _gap * (arenaPulsoStars - 1),
          _size,
        ),
        painter: _MiniStarsPainter(rating),
      );
}

class _MiniStarsPainter extends CustomPainter {
  const _MiniStarsPainter(this.rating);

  final int rating;

  @override
  void paint(Canvas canvas, Size size) {
    const step = PulsoMiniStars._size + PulsoMiniStars._gap;
    final color = PulsoLook.star(arenaPulsoMoodOf(rating));
    for (var star = 1; star <= arenaPulsoStars; star++) {
      final on = star <= rating;
      canvas
        ..save()
        ..translate(step * (star - 1), 0)
        ..scale(PulsoMiniStars._size / PulsoTrackPainter._grid)
        ..drawPath(
          PulsoTrackPainter._starPath,
          Paint()..color = on ? color : PulsoLook.white(0.08),
        )
        ..drawPath(
          PulsoTrackPainter._starPath,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = PulsoTrackPainter._stroke
            ..strokeJoin = StrokeJoin.round
            ..color = on ? color : PulsoLook.white(0.62),
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_MiniStarsPainter old) => old.rating != rating;
}
