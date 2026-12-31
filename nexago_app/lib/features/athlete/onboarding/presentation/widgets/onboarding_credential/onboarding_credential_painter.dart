import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../../../auth/presentation/widgets/auth_loading_credential/credential_perspective.dart';
import '../../../domain/onboarding_credential_layout.dart';
import '../../../domain/onboarding_credential_motion.dart';
import '../../../domain/onboarding_credential_shape.dart';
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
  static const double _lanyardTuck = 110;
  static const double _exitRoom = 90;

  @override
  void paint(Canvas canvas, Size size) {
    final motion = controller.motion;
    final seat = layout.seatAt(
      motion.travel,
      reveal: motion.reveal,
      tuck: motion.tuck,
    );
    final shape = layout.shapeAt(motion.reveal, motion.tuck);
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
            motion.waiting * OnboardingCredentialLayout.waitingDrop -
            motion.exit * (seat.top / seat.scale + shape.height + _exitRoom),
      );
    // Como faixa ela fica rente ao fundo, e a sombra cairia no título do passo.
    // No passo 3 os campos passam por baixo e ela volta a ter alguma.
    _paintShadow(
      canvas,
      tilt,
      1 - 0.8 * motion.travelUnit + 0.3 * motion.revealUnit,
      shape.height,
    );

    // Encolhida, a peça encosta no alto e o cordão some por trás do relógio.
    final away = -_lanyardDrop * motion.lanyardAway -
        _lanyardTuck * shape.tuck * shape.reveal;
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
      shape: shape,
      badge: layout.isSideBySide ? motion.revealUnit : 0,
      // Deitado a peça não sobe: o nome fica.
      identityOpacity: layout.isSideBySide ? 1 : 1 - motion.travelUnit,
    );
    canvas
      ..restore()
      ..save()
      ..translate(0, away);
    OnboardingLanyard.paintClip(canvas);
    canvas.restore();
    _paintChad(canvas, motion, shape);
    canvas.restore();
  }

  void _paintShadow(
    Canvas canvas,
    ({double x, double y, double z}) tilt,
    double strength,
    double height,
  ) {
    final rect = Rect.fromLTRB(10, math.min(30, height * 0.3), 302, height + 26)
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
  void _paintChad(
    Canvas canvas,
    OnboardingCredentialMotion motion,
    OnboardingCredentialShape shape,
  ) {
    final progress = motion.chad;
    final field = motion.chadField;
    if (progress == null || progress < 0 || field == null) return;
    final x = _fall.transform(progress);
    final opacity = progress < 0.7 ? 1.0 : (1 - progress) / 0.3;
    const box = Rect.fromLTWH(0, 0, 15, 30);
    final size = shape.punchRadius / 15;
    final punch = shape.punchOf(field);
    final half = Path()
      ..moveTo(15, 0)
      ..arcToPoint(
        const Offset(15, 30),
        radius: const Radius.circular(15),
        clockwise: false,
      );
    canvas
      ..save()
      ..translate(punch.dx - 7.5 * size + 14 * x, punch.dy + 250 * x)
      ..rotate(230 * x * math.pi / 180)
      ..scale(size)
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
