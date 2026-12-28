import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../../../domain/arena_review_pulso_logic.dart';
import 'pulso_look.dart';

/// Luz do palco: a força de cada refletor, a cor, o quanto o feixe desce e a poça
/// de luz no chão.
@immutable
class _Light {
  const _Light({
    required this.beams,
    required this.color,
    required this.stretch,
    required this.pool,
    required this.poolY,
  });

  factory _Light.of(ArenaPulsoStage stage, int? rating) {
    final low = stage == ArenaPulsoStage.rate || stage == ArenaPulsoStage.write;
    return _Light(
      beams: arenaPulsoBeams(rating),
      color: PulsoLook.light(arenaPulsoMoodOf(rating)),
      stretch: switch (stage) {
        ArenaPulsoStage.rate => 0.82,
        ArenaPulsoStage.write => 0.6,
        _ => 1,
      },
      pool: rating == null
          ? 0
          : stage == ArenaPulsoStage.write
              ? 0.1
              : 0.17,
      poolY: low ? 460 : 640,
    );
  }

  final List<double> beams;
  final Color color;
  final double stretch;
  final double pool;

  /// Centro da poça na altura do desenho.
  final double poolY;

  static _Light lerp(_Light a, _Light b, double t) => _Light(
        beams: [
          for (var i = 0; i < a.beams.length; i++)
            lerpDouble(a.beams[i], b.beams[i], t)!,
        ],
        color: Color.lerp(a.color, b.color, t)!,
        stretch: lerpDouble(a.stretch, b.stretch, t)!,
        pool: lerpDouble(a.pool, b.pool, t)!,
        poolY: lerpDouble(a.poolY, b.poolY, t)!,
      );
}

class _LightTween extends Tween<_Light> {
  _LightTween({super.end});

  @override
  _Light lerp(double t) => _Light.lerp(begin!, end!, t);
}

/// Os cinco refletores, um acima de cada estrela.
class PulsoBeams extends StatelessWidget {
  const PulsoBeams({
    super.key,
    required this.metrics,
    required this.stage,
    required this.rating,
    required this.invite,
  });

  final ArenaPulsoMetrics metrics;
  final ArenaPulsoStage stage;
  final int? rating;
  final Animation<double> invite;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<_Light>(
        tween: _LightTween(end: _Light.of(stage, rating)),
        duration: PulsoMotion.of(context, PulsoMotion.stage),
        curve: PulsoMotion.ease,
        builder: (_, light, _) => CustomPaint(
          painter: _BeamsPainter(
            light: light,
            metrics: metrics,
            invite: rating == null ? invite : null,
          ),
        ),
      );
}

class _BeamsPainter extends CustomPainter {
  _BeamsPainter({
    required this.light,
    required this.metrics,
    required this.invite,
  }) : super(repaint: invite);

  final _Light light;
  final ArenaPulsoMetrics metrics;

  /// Só existe enquanto não há nota.
  final Animation<double>? invite;

  // Medidas do desenho, na altura de 844.
  static const double _designHeight = 844;
  static const double _top = -30;
  static const double _bottom = 560;
  static const double _topHalf = 7;
  static const double _bottomHalf = 74;
  static const double _blur = 9;
  static const double _inviteStrength = 0.5;

  /// Os feixes se abrem um pouco em cima e se fecham embaixo.
  static const double _topSpread = 1.12;
  static const double _bottomSpread = 0.86;
  static const Size _pool = Size(510, 560);

  @override
  void paint(Canvas canvas, Size size) {
    _paintPool(canvas, size);
    for (var star = 1; star <= arenaPulsoStars; star++) {
      final strength = invite == null
          ? light.beams[star - 1]
          : arenaPulsoInvitePulse(invite!.value, star) * _inviteStrength;
      if (strength > 0) _paintBeam(canvas, size, star, strength);
    }
  }

  void _paintBeam(Canvas canvas, Size size, int star, double strength) {
    final middle = size.width / 2;
    final fromMiddle = metrics.columnLeft +
        ArenaPulsoMetrics.margin +
        arenaPulsoStarCenter(star, metrics.trackWidth) -
        middle;
    final head = middle + fromMiddle * _topSpread;
    final foot = middle + fromMiddle * _bottomSpread;
    final bottom = _bottom / _designHeight * size.height * light.stretch;
    final beam = Path()
      ..moveTo(head - _topHalf, _top)
      ..lineTo(head + _topHalf, _top)
      ..lineTo(foot + _bottomHalf, bottom)
      ..lineTo(foot - _bottomHalf, bottom)
      ..close();
    Color lit(double alpha) => light.color.withValues(alpha: alpha * strength);
    canvas.drawPath(
      beam,
      Paint()
        ..blendMode = BlendMode.screen
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, _blur)
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [lit(0.95), lit(0.42), lit(0)],
          stops: const [0, 0.35, 1],
        ).createShader(Rect.fromLTRB(0, _top, size.width, bottom)),
    );
  }

  void _paintPool(Canvas canvas, Size size) {
    if (light.pool <= 0) return;
    final center = Offset(
      size.width / 2,
      light.poolY / _designHeight * size.height,
    );
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..scale(1, _pool.height / _pool.width);
    final radius = _pool.width / 2;
    canvas
      ..drawCircle(
        Offset.zero,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              light.color.withValues(alpha: light.pool),
              light.color.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: Offset.zero, radius: radius)),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_BeamsPainter old) =>
      old.light != light || old.metrics != metrics || old.invite != invite;
}
