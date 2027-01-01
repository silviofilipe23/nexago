import 'package:flutter/widgets.dart';

import '../../../../../auth/presentation/widgets/credential/credential_grip.dart';
import 'onboarding_credential_controller.dart';

/// Onde a mão pega a credencial do cadastro.
class OnboardingCredentialHandle extends StatelessWidget {
  const OnboardingCredentialHandle({
    super.key,
    required this.controller,
    required this.semanticLabel,
    required this.onDragged,
    required this.onRelease,
  });

  final OnboardingCredentialController controller;
  final String semanticLabel;
  final VoidCallback onDragged;

  /// [cancelled]: o sistema tomou o gesto.
  final void Function({required bool cancelled}) onRelease;

  @override
  Widget build(BuildContext context) => CredentialGrip(
        controller: controller,
        semanticLabel: semanticLabel,
        onDragged: onDragged,
        onRelease: onRelease,
      );
}
