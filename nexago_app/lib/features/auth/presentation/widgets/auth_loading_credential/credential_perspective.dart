import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../domain/credential_pose.dart';

/// Distância do olho ao palco.
const double _eyeDistance = 900;

/// Inclinação da peça em volta do meio do palco, com perspectiva.
Matrix4 credentialMatrixOf(CredentialPose pose) {
  const center = CredentialStage.center;
  final tilt = pose.tilt;
  return Matrix4.translationValues(center.dx, center.dy, 0)
    ..multiply(Matrix4.identity()..setEntry(3, 2, -1 / _eyeDistance))
    ..multiply(Matrix4.translationValues(0, 0, -pose.push))
    ..multiply(Matrix4.rotationX(_radians(tilt.x)))
    ..multiply(Matrix4.rotationY(_radians(tilt.y)))
    ..multiply(Matrix4.rotationZ(_radians(tilt.z)))
    ..multiply(Matrix4.translationValues(-center.dx, -center.dy, 0));
}

double _radians(double degrees) => degrees * math.pi / 180;
