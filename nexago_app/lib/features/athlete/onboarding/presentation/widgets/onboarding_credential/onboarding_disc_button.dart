import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/onboarding_credential_layout.dart';
import '../../../domain/onboarding_credential_shape.dart';
import 'onboarding_credential_controller.dart';

/// O disco da credencial como botão, no passo 3: acompanha a peça e escolhe a
/// foto.
class OnboardingDiscButton extends StatelessWidget {
  const OnboardingDiscButton({
    super.key,
    required this.controller,
    required this.layout,
    required this.hasPhoto,
    required this.onPressed,
  });

  final OnboardingCredentialController controller;
  final OnboardingCredentialLayout layout;
  final bool hasPhoto;
  final VoidCallback onPressed;

  static const double _minSide = 48;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: controller,
        builder: (_, child) => Positioned.fromRect(
          rect: _rect(),
          child: child ?? const SizedBox.shrink(),
        ),
        child: Semantics(
          button: true,
          label: hasPhoto ? 'Trocar foto de perfil' : 'Escolher foto de perfil',
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onPressed,
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );

  Rect _rect() {
    final motion = controller.motion;
    final seat = layout.seatAt(
      motion.travel,
      reveal: motion.reveal,
      tuck: motion.tuck,
    );
    final disc = layout.shapeAt(motion.reveal, motion.tuck).disc;
    final side = math.max(_minSide, disc.width * seat.scale);
    return Rect.fromCenter(
      center: Offset(
        layout.centerX +
            (disc.center.dx - OnboardingCredentialCard.size.width / 2) *
                seat.scale,
        seat.top + disc.center.dy * seat.scale + motion.pull,
      ),
      width: side,
      height: side,
    );
  }
}
