import 'package:flutter/material.dart';

import 'onboarding_credential_tones.dart';
import 'onboarding_opening_controls.dart';

/// A barra de baixo de um passo: voltar e a ação.
class OnboardingStepActions extends StatelessWidget {
  const OnboardingStepActions({
    super.key,
    required this.tones,
    required this.label,
    required this.onPressed,
    required this.onBack,
    this.isBusy = false,
    this.busyLabel,
  });

  static const double side = 16;
  static const double _gap = 8;

  final OnboardingCredentialTones tones;
  final String label;

  /// Nulo: travado.
  final VoidCallback? onPressed;
  final VoidCallback onBack;
  final bool isBusy;
  final String? busyLabel;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: side),
        child: Row(
          children: [
            OnboardingIconButton(
              icon: Icons.arrow_back_rounded,
              label: 'Voltar',
              onPressed: onBack,
              tones: tones,
              size: OnboardingPrimaryButton.height,
              radius: 16,
            ),
            const SizedBox(width: _gap),
            Expanded(
              child: OnboardingPrimaryButton(
                label: label,
                onPressed: onPressed,
                tones: tones,
                isBusy: isBusy,
                busyLabel: busyLabel,
              ),
            ),
          ],
        ),
      );
}
