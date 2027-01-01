import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_credential_tones.dart';
import '../../../domain/login_credential_motion.dart';
import '../../../domain/login_credential_shape.dart';

const Color _bulb = Color(0xFFFFC08A);
const Color _rimShade = Color(0x73000000);

/// A senha furada na chapa: uma luz laranja atrás de cada furo, que corre de um
/// para o outro enquanto o login não volta.
void paintLoginPasswordHoles(
  Canvas canvas,
  LoginCredentialMotion motion, {
  required Rect input,
  required OnboardingCredentialTones tones,
  required bool hasFailed,
}) {
  final count = motion.holes;
  if (count == 0) return;
  final holes = LoginPasswordHoles.of(count, width: input.width);
  final light = hasFailed ? tones.danger : AppColors.brand;
  final halo = Path();
  final cuts = <({Offset center, double radius, double glow})>[];
  for (var i = 0; i < count; i++) {
    final center = holes.centerOf(i, input);
    _paintChad(canvas, motion.chad(i), center, holes.radius, tones);
    final radius = holes.radius * motion.hole(i);
    if (radius <= 0) continue;
    cuts.add((
      center: center,
      radius: radius,
      glow: _glowAt(motion.sweep, i, count),
    ));
    halo.addOval(Rect.fromCircle(center: center, radius: radius * 1.5));
  }
  canvas.drawPath(
    halo,
    Paint()
      ..color = light.withValues(alpha: 0.42)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.5),
  );
  for (final cut in cuts) {
    final bounds = Rect.fromCircle(center: cut.center, radius: cut.radius);
    canvas
      ..drawOval(
        bounds,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0, 0.35),
            colors: [
              Color.lerp(light, _bulb, hasFailed ? 0.25 : cut.glow) ?? light,
              light,
            ],
          ).createShader(bounds),
      )
      // A espessura da chapa, na borda de cima do furo.
      ..drawArc(
        bounds.deflate(0.5),
        math.pi * 1.08,
        math.pi * 0.84,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..color = _rimShade,
      );
  }
}

/// Parada a luz é igual em todos; correndo, acende quem ela alcança.
double _glowAt(double? sweep, int index, int count) {
  if (sweep == null) return 0.55;
  final at = sweep * 1.5 - 0.25;
  final away = ((index + 0.5) / count - at).abs();
  return 1 - (away / 0.25).clamp(0, 1).toDouble();
}

/// O disquinho que caiu do furo.
void _paintChad(
  Canvas canvas,
  double? progress,
  Offset center,
  double radius,
  OnboardingCredentialTones tones,
) {
  if (progress == null) return;
  canvas.drawOval(
    Rect.fromCenter(
      center: center + Offset(10 * progress, 110 * progress * progress),
      width: 2 * radius,
      // Cai rodando: de perfil vira um risco.
      height: 2 * radius * math.cos(progress * 9).abs(),
    ),
    Paint()
      ..color = tones.palette.pending.withValues(alpha: 1 - progress),
  );
}
