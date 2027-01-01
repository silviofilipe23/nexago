import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_credential_tones.dart';
import '../../../../athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_opening_controls.dart';

/// O recado de quem está com a credencial na mão: o que soltar vai fazer.
class CredentialDragMessage extends StatelessWidget {
  const CredentialDragMessage({
    super.key,
    required this.title,
    required this.body,
    required this.isArmed,
    required this.tones,
  });

  final String title;
  final String body;

  /// Já passou do ponto: soltar vale.
  final bool isArmed;
  final OnboardingCredentialTones tones;

  static const double _titleSize = 28;
  static const double _titleLine = 34;
  static const double _gap = 8;
  static const double _bodySize = 16;
  static const double _bodyLine = 22;

  static double heightOf(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    return scaler.scale(onboardingTextSize(_titleSize)) *
            _titleLine /
            _titleSize +
        _gap +
        scaler.scale(onboardingTextSize(_bodySize)) * _bodyLine / _bodySize;
  }

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              children: [
                Text(
                  title,
                  style: AppTypography.soraRegular(
                    fontSize: onboardingTextSize(_titleSize),
                    height: _titleLine / _titleSize,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.9,
                    color: isArmed ? tones.palette.text : tones.hintText,
                  ),
                ),
                const SizedBox(height: _gap),
                Text(
                  body,
                  style: AppTypography.ui(
                    fontSize: onboardingTextSize(_bodySize),
                    height: _bodyLine / _bodySize,
                    color: tones.palette.textSoft,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}
