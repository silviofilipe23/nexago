import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../domain/credential_pose.dart';

/// Distância do olho ao palco.
const double _eyeDistance = 900;

/// Inclinação da peça em volta do meio do palco, com perspectiva.
Matrix4 credentialMatrixOf(CredentialPose pose) => credentialTiltMatrix(
      tilt: pose.tilt,
      pivot: CredentialStage.center,
      eye: CredentialStage.center,
      push: pose.push,
    );

/// Inclinação em graus em volta de [pivot], vista de frente para [eye].
Matrix4 credentialTiltMatrix({
  required ({double x, double y, double z}) tilt,
  required Offset pivot,
  required Offset eye,
  double eyeDistance = _eyeDistance,
  double push = 0,
}) =>
    Matrix4.translationValues(eye.dx, eye.dy, 0)
      ..multiply(Matrix4.identity()..setEntry(3, 2, -1 / eyeDistance))
      ..multiply(
        Matrix4.translationValues(pivot.dx - eye.dx, pivot.dy - eye.dy, -push),
      )
      ..multiply(Matrix4.rotationX(_radians(tilt.x)))
      ..multiply(Matrix4.rotationY(_radians(tilt.y)))
      ..multiply(Matrix4.rotationZ(_radians(tilt.z)))
      ..multiply(Matrix4.translationValues(-pivot.dx, -pivot.dy, 0));

double _radians(double degrees) => degrees * math.pi / 180;
