import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../../athlete/onboarding/domain/onboarding_credential_layout.dart';
import '../../../../athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_lanyard_painter.dart';
import '../../../domain/login_credential_layout.dart';
import '../../../domain/login_credential_motion.dart';
import '../../../domain/login_credential_shape.dart';
import '../auth_loading_credential/credential_perspective.dart';

/// Dos pontos da peça para a tela, com o balanço e o puxão mas ainda sem a
/// inclinação: o cordão vai aqui.
Matrix4 loginHangMatrix(
  LoginCredentialLayout layout,
  LoginCredentialMotion motion,
) {
  final seat = layout.seatAt(motion.open);
  const pivot = OnboardingLanyard.pivot;
  return Matrix4.translationValues(
    seat.centerX + motion.shake,
    seat.top,
    0,
  )
    ..multiply(Matrix4.diagonal3Values(seat.scale, seat.scale, 1))
    ..multiply(
      Matrix4.translationValues(
        pivot.dx - LoginCredentialShape.width / 2,
        pivot.dy,
        0,
      ),
    )
    ..multiply(Matrix4.rotationZ(motion.swing * math.pi / 180))
    ..multiply(
      Matrix4.translationValues(
        -pivot.dx,
        -pivot.dy +
            motion.pull / seat.scale +
            motion.waiting * OnboardingCredentialLayout.waitingDrop,
        0,
      ),
    );
}

/// A peça que se vê: virada de mais, é o verso, de frente para quem olha.
({({double x, double y, double z}) tilt, bool isBack}) loginFacing(
  ({double x, double y, double z}) tilt,
) {
  final isBack = math.cos(tilt.y * math.pi / 180) < 0;
  if (!isBack) return (tilt: tilt, isBack: false);
  return (
    tilt: (x: tilt.x, y: tilt.y - 180 * tilt.y.sign, z: -tilt.z),
    isBack: true,
  );
}

Matrix4 loginTiltMatrix(
  ({double x, double y, double z}) tilt, {
  required double height,
}) =>
    credentialTiltMatrix(
      tilt: tilt,
      pivot: OnboardingLanyard.hang,
      eye: Offset(LoginCredentialShape.width / 2, height / 2),
      eyeDistance: OnboardingLanyard.eyeDistance,
    );

/// De onde os campos ficam quando abertos para onde a peça está agora: eles
/// balançam com ela em vez de serem desenhados duas vezes.
Matrix4 loginFieldsMatrix(
  LoginCredentialLayout layout,
  LoginCredentialMotion motion,
) {
  final rect = layout.rectOf(layout.form);
  final unit = 1 / layout.form.scale;
  return Matrix4.translationValues(-rect.left, -rect.top, 0)
    ..multiply(loginHangMatrix(layout, motion))
    ..multiply(loginTiltMatrix(motion.tilt, height: layout.shape.height))
    ..multiply(Matrix4.diagonal3Values(unit, unit, 1));
}
