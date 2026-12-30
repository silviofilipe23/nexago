import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../domain/credential_pose.dart';
import '../../../domain/credential_progress.dart';
import 'credential_palette.dart';

const double _outlineRadius = 17;

/// O corte é visto de lado: o miolo aparece como uma lua na borda do furo.
const double _coreRadius = 17.5;
const Offset _coreOffset = Offset(4.5, 1);

Offset credentialPunchCenter(Rect card, int index) => Offset(
      card.right,
      card.top + CredentialStage.punchTop + CredentialStage.punchGap * index,
    );

void paintCredentialPunch(
  Canvas canvas, {
  required Offset center,
  required CredentialPunchPose pose,
  required CredentialPalette palette,
  required double opacity,
}) {
  if (pose.punch == CredentialPunch.done) {
    _paintCore(canvas, center, pose.scale, opacity);
  }
  final shown = opacity * pose.outlineOpacity;
  if (shown <= 0) return;
  switch (pose.punch) {
    case CredentialPunch.pending || CredentialPunch.done:
      _paintDashes(
          canvas, center, _stroke(palette.pending, shown, 1.6), 4, 4.9);
    case CredentialPunch.missed:
      _paintDashes(
          canvas, center, _stroke(palette.missed, shown, 3.2), 7, 4.13);
    case CredentialPunch.active:
      canvas
        ..drawCircle(
          center,
          _outlineRadius,
          Paint()..color = palette.active.withValues(alpha: pose.glow * shown),
        )
        ..drawCircle(
          center,
          _outlineRadius,
          _stroke(palette.active, shown, 2.6),
        );
  }
}

Paint _stroke(Color color, double opacity, double width) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..color = color.withValues(alpha: opacity);

void _paintCore(Canvas canvas, Offset center, double scale, double opacity) {
  final hole = Rect.fromCircle(
    center: center,
    radius: CredentialStage.punchRadius * scale,
  );
  final beyond = Rect.fromCircle(
    center: center + _coreOffset * scale,
    radius: _coreRadius * scale,
  );
  canvas.drawPath(
    Path.combine(
      PathOperation.difference,
      Path()..addOval(hole),
      Path()..addOval(beyond),
    ),
    Paint()..color = AppColors.brand.withValues(alpha: opacity),
  );
}

void _paintDashes(
  Canvas canvas,
  Offset center,
  Paint paint,
  double dash,
  double gap,
) {
  const start = 2.0;
  const length = 2 * math.pi * _outlineRadius;
  final rect = Rect.fromCircle(center: center, radius: _outlineRadius);
  for (var at = -start; at < length - start; at += dash + gap) {
    canvas.drawArc(
      rect,
      at / _outlineRadius,
      dash / _outlineRadius,
      false,
      paint,
    );
  }
}
