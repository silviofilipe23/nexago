import 'package:flutter/widgets.dart';

import '../../../domain/onboarding_credential_layout.dart';
import '../../../domain/onboarding_credential_shape.dart';
import 'onboarding_credential_controller.dart';
import 'onboarding_credential_tones.dart';

/// O clarão atrás da credencial: um fim de tarde fora de foco. Acompanha a
/// peça de leve e se apaga nos passos.
class OnboardingOpeningBackdropPainter extends CustomPainter {
  OnboardingOpeningBackdropPainter({
    required this.controller,
    required this.layout,
    required this.tones,
  }) : super(repaint: controller);

  final OnboardingCredentialController controller;
  final OnboardingCredentialLayout layout;
  final OnboardingCredentialTones tones;

  @override
  void paint(Canvas canvas, Size size) {
    final motion = controller.motion;
    canvas.drawRect(Offset.zero & size, Paint()..color = tones.palette.canvas);
    final card = layout.rectOf(layout.welcome);
    final unit = card.height / OnboardingCredentialCard.size.height;
    final shift = Offset(
      motion.tilt.y * 0.5,
      -motion.pull * 0.05 - motion.travel * 60,
    );
    final dim = 1 - 0.62 * motion.travelUnit;
    void glow(double x, double y, Size radii, double strength) {
      final center = Offset(x, card.top + y * unit) + shift;
      canvas
        ..save()
        ..translate(center.dx, center.dy)
        ..scale(radii.width * unit / 100, radii.height * unit / 100)
        ..drawCircle(
          Offset.zero,
          100,
          Paint()
            ..shader = RadialGradient(
              colors: [
                for (final alpha in _falloff)
                  tones.glow.withValues(
                    alpha: tones.glow.a * alpha * strength * dim,
                  ),
              ],
              stops: _stops,
            ).createShader(Rect.fromCircle(center: Offset.zero, radius: 100)),
        )
        ..restore();
    }

    glow(size.width + 6, 252, const Size(320, 235), 1);
    glow(size.width + 10, 90, const Size(300, 210), 0.38);
    glow(size.width * 0.5, 190, const Size(330, 230), 0.2);
    glow(-10, 272, const Size(250, 190), 0.36);
  }

  /// Queda de sino: em degraus retos o clarão ganharia uma borda.
  static const List<double> _falloff = [1, 0.82, 0.46, 0.18, 0.05, 0];
  static const List<double> _stops = [0, 0.2, 0.42, 0.64, 0.84, 1];

  @override
  bool shouldRepaint(OnboardingOpeningBackdropPainter old) =>
      old.controller != controller ||
      old.layout != layout ||
      old.tones != tones;
}
