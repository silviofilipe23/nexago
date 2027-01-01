import 'package:flutter/widgets.dart';

import '../../../../athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_credential_plastic.dart';
import '../../../../athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_lanyard_painter.dart';
import '../../../domain/login_credential_layout.dart';
import '../../../domain/login_credential_motion.dart';
import '../credential/credential_motion_controller.dart';
import 'login_credential_face.dart';
import 'login_credential_placement.dart';

typedef LoginCredentialController
    = CredentialMotionController<LoginCredentialMotion>;

/// A credencial do login pendurada na tela inteira. Repinta com o relógio, sem
/// reconstruir widget nenhum.
class LoginCredentialPainter extends CustomPainter {
  LoginCredentialPainter({
    required this.controller,
    required this.scroll,
    required this.layout,
    required this.face,
  }) : super(repaint: Listenable.merge([controller, scroll]));

  final LoginCredentialController controller;

  /// Com a letra grande ou a tela curta os campos rolam, e a peça vai junto.
  final ScrollController scroll;
  final LoginCredentialLayout layout;
  final LoginCredentialFace face;

  @override
  void paint(Canvas canvas, Size size) {
    final motion = controller.motion;
    final height = layout.shape.height;
    final facing = loginFacing(motion.tilt);
    final away = -OnboardingLanyard.drop * motion.lanyardAway;
    canvas
      ..save()
      ..translate(0, scroll.hasClients ? -scroll.offset : 0)
      ..transform(loginHangMatrix(layout, motion).storage);
    OnboardingCredentialPlastic(face.tones).paintShadow(
      canvas,
      tilt: facing.tilt,
      strength: 1,
      height: height,
    );
    canvas
      ..save()
      ..translate(0, away);
    OnboardingLanyard.paintStraps(canvas);
    canvas
      ..restore()
      ..save()
      ..transform(loginTiltMatrix(facing.tilt, height: height).storage);
    if (facing.isBack) {
      face.paintBack(canvas, motion, tilt: facing.tilt);
    } else {
      face.paintFront(canvas, motion, tilt: facing.tilt);
    }
    canvas
      ..restore()
      ..translate(0, away);
    OnboardingLanyard.paintClip(canvas);
    canvas.restore();
  }

  @override
  bool shouldRepaint(LoginCredentialPainter old) =>
      old.controller != controller ||
      old.scroll != scroll ||
      old.layout != layout ||
      old.face != face;
}
