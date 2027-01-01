import 'package:flutter/widgets.dart';

import '../../../domain/onboarding_credential_layout.dart';
import '../../../domain/onboarding_credential_motion.dart';
import 'onboarding_credential_controller.dart';
import 'onboarding_credential_face.dart';
import 'onboarding_credential_painter.dart';
import 'onboarding_credential_text.dart';
import 'onboarding_credential_tones.dart';

/// Despede a credencial por cima da troca de tela: o último picote fura, ela
/// aparece completa e sobe pelo cordão enquanto o destino entra por baixo.
///
/// É só desenho, numa camada do navegador raiz: não recebe toque, e a navegação
/// não espera por ela.
void startOnboardingCredentialExit(
  OverlayState overlay, {
  required OnboardingCredentialLayout layout,
  required OnboardingCredentialContent content,
  required OnboardingCredentialTones tones,
  required double tuck,
}) {
  late final OverlayEntry entry;
  // A foto é de quem chama, que pode sair antes.
  final photo = content.photo?.clone();
  entry = OverlayEntry(
    builder: (_) => _CredentialExit(
      layout: layout,
      content: OnboardingCredentialContent(
        identity: content.identity,
        sport: content.sport,
        level: content.level,
        photo: photo,
        isComplete: true,
      ),
      tones: tones,
      tuck: tuck,
      onDone: () => entry
        ..remove()
        ..dispose(),
    ),
  );
  overlay.insert(entry);
}

class _CredentialExit extends StatefulWidget {
  const _CredentialExit({
    required this.layout,
    required this.content,
    required this.tones,
    required this.tuck,
    required this.onDone,
  });

  final OnboardingCredentialLayout layout;
  final OnboardingCredentialContent content;
  final OnboardingCredentialTones tones;
  final double tuck;
  final VoidCallback onDone;

  @override
  State<_CredentialExit> createState() => _CredentialExitState();
}

class _CredentialExitState extends State<_CredentialExit>
    with SingleTickerProviderStateMixin {
  late final OnboardingCredentialFace _face = OnboardingCredentialFace(
    content: widget.content,
    tones: widget.tones,
  );
  late final OnboardingCredentialController _controller;

  @override
  void initState() {
    super.initState();
    final motion =
        OnboardingCredentialMotion(stage: OnboardingOpeningStage.profile)
          ..prefill(OnboardingCredentialField.sport)
          ..prefill(OnboardingCredentialField.level)
          ..tuck = widget.tuck
          ..leave();
    _controller = OnboardingCredentialController(this, motion)
      ..addListener(_onTick)
      ..run();
  }

  @override
  void dispose() {
    _controller.dispose();
    _face.dispose();
    widget.content.photo?.dispose();
    super.dispose();
  }

  void _onTick() {
    if (_controller.motion.exit < 1) return;
    _controller.removeListener(_onTick);
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: ExcludeSemantics(
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size.infinite,
              painter: OnboardingCredentialPainter(
                controller: _controller,
                layout: widget.layout,
                face: _face,
              ),
            ),
          ),
        ),
      );
}
