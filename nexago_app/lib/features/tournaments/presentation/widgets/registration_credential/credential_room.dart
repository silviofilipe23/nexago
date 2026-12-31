import 'package:flutter/material.dart';

import '../../../domain/registration_credential/credential_front.dart';
import 'credential_look.dart';

/// O fundo, com a luz da cor do estado atrás da credencial.
class CredentialBackdrop extends StatelessWidget {
  const CredentialBackdrop({super.key, required this.tone});

  /// Sem luz enquanto não se sabe o estado.
  final CredentialTone? tone;

  static double _strength(CredentialTone tone) => switch (tone) {
    CredentialTone.good => 0.26,
    CredentialTone.warning => 0.24,
    CredentialTone.danger => 0.20,
    CredentialTone.neutral => 0.16,
  };

  @override
  Widget build(BuildContext context) {
    final room = CredentialRoom.of(context);
    final tone = this.tone;
    final light = tone == null
        ? const Color(0x00FFFFFF)
        : CredentialLook.tone(
            tone,
          ).withValues(alpha: (_strength(tone) * room.glow).clamp(0, 1));
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, .6, 1],
          colors: room.canvas,
        ),
      ),
      child: TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: light),
        duration: CredentialLook.motion(context, CredentialLook.tint),
        builder: (_, color, _) => CustomPaint(
          size: Size.infinite,
          painter: _LightPainter(color ?? light),
        ),
      ),
    );
  }
}

class _LightPainter extends CustomPainter {
  const _LightPainter(this.color);

  final Color color;

  static const Alignment _center = Alignment(0.28, -0.29);

  @override
  void paint(Canvas canvas, Size size) {
    final area = Rect.fromCenter(
      center: _center.alongSize(size),
      width: size.width * 1.75,
      height: size.height,
    );
    canvas.drawRect(
      area,
      Paint()
        ..shader = RadialGradient(
          colors: [color, color.withValues(alpha: 0)],
          // Oval: acompanha a credencial em pé.
          transform: _Oval(area),
        ).createShader(area),
    );
  }

  @override
  bool shouldRepaint(_LightPainter old) => old.color != color;
}

class _Oval extends GradientTransform {
  const _Oval(this.area);

  final Rect area;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    final side = area.shortestSide;
    return Matrix4.translationValues(area.center.dx, area.center.dy, 0)
      ..scaleByDouble(area.width / side, area.height / side, 1, 1)
      ..translateByDouble(-area.center.dx, -area.center.dy, 0, 1);
  }
}
