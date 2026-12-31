import 'package:flutter/material.dart';

import '../../../../../../core/theme/app_typography.dart';
import '../../../domain/athlete_onboarding_draft.dart';
import '../../../domain/athlete_onboarding_options.dart';
import 'onboarding_credential_tones.dart';
import 'onboarding_opening_controls.dart';

/// "Passo N de 3", o título e a frase de um passo, com a saída ao lado.
class OnboardingCredentialStepHeader extends StatelessWidget {
  const OnboardingCredentialStepHeader({
    super.key,
    required this.step,
    required this.title,
    this.highlight,
    required this.subtitle,
    required this.tones,
    required this.onSignOut,
  });

  /// A altura com a letra padrão, para quem divide o que sobra.
  static const double height = 71;

  final AthleteOnboardingStep step;
  final String title;

  /// O trecho de [title] que sai em laranja.
  final String? highlight;
  final String subtitle;
  final OnboardingCredentialTones tones;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 4, right: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Passo ${step.stepIndex} de '
                        '${AthleteOnboardingOptions.totalSteps}',
                        style: AppTypography.soraRegular(
                          fontSize: onboardingTextSize(13),
                          height: 16 / 13,
                          color: tones.accentText,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Semantics(
                        header: true,
                        // Numa linha só: quebrado, tomaria o lugar das opções.
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: _title(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              OnboardingIconButton(
                icon: Icons.logout_rounded,
                label: 'Sair',
                onPressed: onSignOut,
                tones: tones,
              ),
            ],
          ),
          const SizedBox(height: 2),
          Padding(
            padding: const EdgeInsets.only(left: 4, right: 12),
            child: Text(
              subtitle,
              style: AppTypography.ui(
                fontSize: onboardingTextSize(14.5),
                height: 20 / 14.5,
                color: tones.hintText,
              ),
            ),
          ),
        ],
      );

  Widget _title() {
    final style = AppTypography.soraRegular(
      fontSize: onboardingTextSize(24),
      height: 30 / 24,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.8,
      color: tones.palette.text,
    );
    final highlight = this.highlight ?? '';
    final at = highlight.isEmpty ? -1 : title.lastIndexOf(highlight);
    if (at < 0) return Text(title, style: style);
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          TextSpan(text: title.substring(0, at)),
          TextSpan(
            text: highlight,
            style: TextStyle(color: tones.accentText),
          ),
          TextSpan(text: title.substring(at + highlight.length)),
        ],
      ),
    );
  }
}
