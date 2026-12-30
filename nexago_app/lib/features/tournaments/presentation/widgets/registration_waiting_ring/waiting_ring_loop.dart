import 'package:flutter/material.dart';

import '../registration_partner_seat/partner_seat_discs.dart';
import '../registration_spot/spot_atoms.dart';
import '../registration_spot/spot_glyph.dart';
import '../registration_spot/spot_look.dart';
import 'waiting_ring_look.dart';

/// O anel já fechado, abraçando os dois.
class WaitingRingLoop extends StatelessWidget {
  const WaitingRingLoop({
    super.key,
    this.from = WaitingRingPlan.loopStart,
    this.to = WaitingRingPlan.loop,
    this.size = WaitingRingPlan.size,
  });

  final Rect from;
  final Rect to;
  final Size size;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<Rect?>(
    tween: RectTween(begin: from, end: to),
    duration: SpotLook.motion(context, WaitingRingLook.embrace),
    curve: SpotLook.curve,
    builder: (_, rect, _) => CustomPaint(
      size: size,
      painter: _LoopPainter(rect ?? to),
    ),
  );
}

class _LoopPainter extends CustomPainter {
  const _LoopPainter(this.rect);

  final Rect rect;

  static const double _width = 10;

  @override
  void paint(Canvas canvas, Size size) {
    final line = RRect.fromRectAndRadius(
      rect,
      Radius.circular(rect.height / 2),
    ).deflate(_width / 2);
    canvas
      ..drawRRect(
        line,
        Paint()
          ..color = WaitingRingLook.green.withValues(alpha: 0.45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = _width * 1.8
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
      )
      ..drawRRect(
        line,
        Paint()
          ..color = WaitingRingLook.green
          ..style = PaintingStyle.stroke
          ..strokeWidth = _width,
      );
  }

  @override
  bool shouldRepaint(_LoopPainter old) => old.rect != rect;
}

/// Uma onda só, saindo do anel fechado.
class WaitingRingWave extends StatelessWidget {
  const WaitingRingWave({super.key});

  static const double _strength = 0.8;
  static const double _reach = 0.16;

  @override
  Widget build(BuildContext context) => SpotEntrance(
    duration: WaitingRingLook.wave,
    delay: WaitingRingLook.afterJoin,
    builder: (_, t, child) => Opacity(
      opacity: t == 0 ? 0 : _strength * (1 - t),
      child: Transform.scale(scale: 1 + _reach * t, child: child),
    ),
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: WaitingRingLook.green, width: 3),
      ),
    ),
  );
}

/// O selo entre os dois discos.
class WaitingRingSeal extends StatelessWidget {
  const WaitingRingSeal({super.key});

  static const double _from = 0.4;

  @override
  Widget build(BuildContext context) => SpotEntrance(
    duration: WaitingRingLook.seal,
    delay: WaitingRingLook.afterJoin,
    builder: (_, t, child) => Opacity(
      opacity: t,
      child: Transform.scale(scale: _from + (1 - _from) * t, child: child),
    ),
    child: PartnerSeatBadge(
      size: WaitingRingPlan.seal.width,
      color: WaitingRingLook.green,
      rim: SpotPalette.of(context).recess,
      rimWidth: 5,
      glyph: SpotGlyph.check,
      ink: WaitingRingLook.onGreen,
      stroke: 3,
    ),
  );
}
