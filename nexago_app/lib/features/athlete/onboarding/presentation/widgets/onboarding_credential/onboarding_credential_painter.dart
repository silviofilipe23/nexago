import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../../../auth/presentation/widgets/auth_loading_credential/credential_perspective.dart';
import '../../../domain/onboarding_credential_layout.dart';
import 'onboarding_credential_controller.dart';
import 'onboarding_credential_face.dart';
import 'onboarding_lanyard_painter.dart';

/// A credencial pendurada na tela inteira. Repinta com o relógio, sem
/// reconstruir widget nenhum.
class OnboardingCredentialPainter extends CustomPainter {
  OnboardingCredentialPainter({
    required this.controller,
    required this.layout,
    required this.face,
  }) : super(repaint: controller);

  final OnboardingCredentialController controller;
  final OnboardingCredentialLayout layout;
  final OnboardingCredentialFace face;

  /// Em volta de onde a peça balança, bem acima dela.
  static const Offset _pivot = Offset(156, -420);

  /// A fenda, por onde a peça vira.
  static const Offset _hang = Offset(156, 22);
  static const Offset _eye = Offset(156, 188);
  static const double _eyeDistance = 1500;

  /// Quanto o cordão desce ao entrar.
  static const double _lanyardDrop = 430;

  @override
  void paint(Canvas canvas, Size size) {
    final motion = controller.motion;
    final seat = layout.seatAt(motion.travel);
    final tilt = motion.tilt;
    canvas
      ..save()
      ..translate(layout.centerX, seat.top)
      ..scale(seat.scale)
      ..translate(-OnboardingCredentialCard.size.width / 2, 0)
      ..translate(_pivot.dx, _pivot.dy)
      ..rotate(motion.swing * math.pi / 180)
      ..translate(-_pivot.dx, -_pivot.dy)
      ..translate(
        0,
        motion.pull / seat.scale +
            motion.waiting * OnboardingCredentialLayout.waitingDrop,
      );
    // Como faixa ela fica rente ao fundo, e a sombra cairia no título do passo.
    _paintShadow(canvas, tilt, 1 - 0.8 * motion.travelUnit);

    final away = -_lanyardDrop * motion.lanyardAway;
    canvas
      ..save()
      ..translate(0, away);
    OnboardingLanyard.paintStraps(canvas);
    canvas
      ..restore()
      ..save()
      ..transform(
        credentialTiltMatrix(
          tilt: tilt,
          pivot: _hang,
          eye: _eye,
          eyeDistance: _eyeDistance,
        ).storage,
      );
    face.paint(
      canvas,
      motion,
      // Deitado a peça não sobe: o nome fica.
      identityOpacity: layout.isSideBySide ? 1 : 1 - motion.travelUnit,
    );
    canvas
      ..restore()
      ..save()
      ..translate(0, away);
    OnboardingLanyard.paintClip(canvas);
    canvas.restore();
    _paintChad(canvas, motion.chad);
    canvas.restore();
  }

  void _paintShadow(
    Canvas canvas,
    ({double x, double y, double z}) tilt,
    double strength,
  ) {
    final rect = Rect.fromLTRB(10, 30, 302, 402)
        .shift(Offset(-tilt.y * 1.1, tilt.x * 1.2));
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(60)),
      Paint()
        ..color = face.tones.shadow
            .withValues(alpha: face.tones.shadow.a * strength)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 26),
    );
  }

  static const Cubic _fall = Cubic(0.45, 0.05, 0.9, 0.6);

  /// A meia-lua que o picote soltou.
  void _paintChad(Canvas canvas, double? progress) {
    if (progress == null || progress < 0) return;
    final x = _fall.transform(progress);
    final opacity = progress < 0.7 ? 1.0 : (1 - progress) / 0.3;
    const box = Rect.fromLTWH(297, 235, 15, 30);
    final half = Path()
      ..moveTo(15, 0)
      ..arcToPoint(
        const Offset(15, 30),
        radius: const Radius.circular(15),
        clockwise: false,
      );
    canvas
      ..save()
      ..translate(box.center.dx + 14 * x, box.center.dy + 250 * x)
      ..rotate(230 * x * math.pi / 180)
      ..translate(-box.width / 2, -box.height / 2)
      ..drawPath(
        half,
        Paint()..color = face.tones.palette.shell.withValues(alpha: opacity),
      )
      ..drawPath(
        half,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = face.tones.palette.active.withValues(alpha: opacity),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(OnboardingCredentialPainter old) =>
      old.controller != controller ||
      old.layout != layout ||
      old.face != face;
}
