import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../../../../core/theme/app_colors.dart';
import '../../../../../auth/domain/credential_motion.dart';
import '../../../../../auth/domain/credential_pose.dart';
import '../../../../../auth/presentation/widgets/auth_loading_credential/credential_disc.dart';
import '../../../domain/onboarding_credential_shape.dart';
import 'onboarding_credential_text.dart';
import 'onboarding_credential_tones.dart';

/// Quem é a pessoa na credencial: o disco da foto e o nome.
class OnboardingCredentialIdentity {
  OnboardingCredentialIdentity({
    required this.text,
    required this.tones,
    required this.photo,
    required this.isComplete,
  });

  final OnboardingCredentialText text;
  final OnboardingCredentialTones tones;
  final ui.Image? photo;

  /// Pronta, a peça não pede mais nada: sai a câmera.
  final bool isComplete;

  static const Rect _bounds =
      Rect.fromLTWH(0, 0, 312, OnboardingCredentialShape.fullHeight);

  /// O rosto dentro do anel do disco.
  static const double _faceRatio = 90 / CredentialStage.discSide;

  /// Como fica na peça inteira. [badge] acende o convite para trocar a foto.
  void paintFull(
    Canvas canvas, {
    required double opacity,
    required double photoIn,
    required double badge,
  }) =>
      _faded(canvas, opacity, () {
        const disc = OnboardingCredentialShape.fullDisc;
        _paintDisc(canvas, disc, photoIn);
        _paintBadge(canvas, disc, badge);
        text.name.paint(canvas, Offset(24, 181 - text.name.height));
        text.account.paint(canvas, Offset(24, 207 - text.account.height / 2));
      });

  /// Como fica no passo 3: aberta, com o nome em duas linhas ao lado da foto; e
  /// encolhida, numa linha só.
  void paintProfile(
    Canvas canvas,
    OnboardingCredentialShape shape, {
    required double opacity,
    required double photoIn,
  }) =>
      _faded(canvas, opacity, () {
        final disc = shape.profileDisc;
        _paintDisc(canvas, disc, photoIn);
        _paintBadge(canvas, disc, credentialUnit(1 - shape.tuck * 2.4));
        final open = text.profileName;
        _faded(
          canvas,
          credentialUnit(1.5 - shape.tuck * 4),
          () => open.paint(canvas, Offset(124, 63 - open.height / 2)),
        );
        final line = text.nameLine;
        _faded(
          canvas,
          credentialUnit(shape.tuck * 4 - 1.3),
          () => line.paint(
            canvas,
            // Junto do disco, que ainda está encolhendo.
            Offset(disc.right + 14, disc.center.dy - line.height / 2),
          ),
        );
      });

  void _paintDisc(Canvas canvas, Rect disc, double photoIn) {
    canvas
      ..save()
      ..translate(disc.left, disc.top)
      ..scale(disc.width / CredentialStage.discSide);
    CredentialDiscPainter(palette: tones.palette, ringWidth: 1.1)
        .paint(canvas, const Size.square(CredentialStage.discSide));
    canvas.restore();
    final photo = this.photo;
    if (photo == null || photoIn <= 0) return;
    final face = Rect.fromCircle(
      center: disc.center,
      radius: disc.width / 2 * _faceRatio * credentialLerp(0.7, 1, photoIn),
    );
    final side = photo.width < photo.height ? photo.width : photo.height;
    canvas
      ..save()
      ..clipPath(Path()..addOval(face))
      ..drawImageRect(
        photo,
        Rect.fromCenter(
          center: Offset(photo.width / 2, photo.height / 2),
          width: side.toDouble(),
          height: side.toDouble(),
        ),
        face,
        Paint()
          ..filterQuality = FilterQuality.medium
          ..color = AppColors.black
              .withValues(alpha: credentialUnit(photoIn * 1.6)),
      )
      ..restore();
  }

  /// A câmera na borda do disco. Laranja enquanto falta a foto.
  void _paintBadge(Canvas canvas, Rect disc, double shown) {
    if (shown <= 0 || isComplete) return;
    final radius = disc.width * 0.15 * shown;
    final center = disc.center +
        Offset(disc.width, disc.height) * 0.345;
    final hasPhoto = photo != null;
    canvas
      ..drawCircle(center, radius + 2.5 * shown, Paint()..color = tones.face[1])
      ..drawCircle(
        center,
        radius,
        Paint()..color = hasPhoto ? tones.palette.badge : AppColors.brand,
      );
    final icon = hasPhoto ? text.cameraDone : text.cameraAsk;
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..scale(radius * 1.2 / icon.height);
    icon.paint(canvas, Offset(-icon.width / 2, -icon.height / 2));
    canvas.restore();
  }

  static void _faded(Canvas canvas, double opacity, VoidCallback paint) {
    if (opacity <= 0) return;
    if (opacity >= 1) return paint();
    canvas.saveLayer(
      _bounds,
      Paint()..color = AppColors.black.withValues(alpha: opacity),
    );
    paint();
    canvas.restore();
  }
}
