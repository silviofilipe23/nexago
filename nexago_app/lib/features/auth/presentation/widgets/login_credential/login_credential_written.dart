import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_credential_tones.dart';
import '../../../../athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_opening_controls.dart';
import '../../../domain/login_credential_shape.dart';
import 'login_credential_face.dart';

const double _inputSize = 21;
const double _inputLine = 26;

/// Quanto a letra do aparelho cresce em relação à do desenho.
double loginLetterOf(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(onboardingTextSize(_inputSize)) /
    _inputSize;

/// A altura da linha escrita, que cresce com [letter].
double loginInputLineOf(double letter) => _inputLine * letter;

TextStyle loginInputStyle(OnboardingCredentialTones tones) =>
    AppTypography.soraRegular(
      fontSize: onboardingTextSize(_inputSize),
      height: _inputLine / _inputSize,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.4,
      color: tones.palette.text,
    ).copyWith(leadingDistribution: TextLeadingDistribution.even);

TextStyle loginNoteStyle([Color? color]) => AppTypography.ui(
      fontSize: onboardingTextSize(13),
      height: LoginCredentialShape.noteHeight / 13,
      fontWeight: FontWeight.w600,
      color: color,
    );

/// Os rótulos das duas linhas e, com a peça em voo, o e-mail que já estava
/// escrito nela. Em pontos da peça.
class LoginCredentialWritten extends StatelessWidget {
  const LoginCredentialWritten({
    super.key,
    required this.shape,
    required this.tones,
    required this.marks,
    this.email,
  });

  final LoginCredentialShape shape;
  final OnboardingCredentialTones tones;
  final LoginCredentialMarks marks;
  final String? email;

  @override
  Widget build(BuildContext context) {
    final email = this.email;
    return ExcludeSemantics(
      child: Stack(
        children: [
          Positioned.fromRect(
            rect: shape.emailLabel,
            child: _label('E-mail', LoginField.email, marks.emailFailed),
          ),
          Positioned.fromRect(
            rect: shape.passwordLabel,
            child: _label('Senha', LoginField.password, marks.passwordFailed),
          ),
          if (email != null)
            Positioned.fromRect(
              rect: shape.emailInput,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  email,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.clip,
                  style: loginInputStyle(tones),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _label(String text, LoginField field, bool hasFailed) => Align(
        alignment: Alignment.centerLeft,
        child: Text(
          text,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.visible,
          style: AppTypography.soraRegular(
            fontSize: onboardingTextSize(13),
            height: 1.2,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
            color: hasFailed
                ? tones.danger
                : marks.focus == field
                    ? tones.palette.text
                    : tones.palette.textSoft,
          ),
        ),
      );
}
