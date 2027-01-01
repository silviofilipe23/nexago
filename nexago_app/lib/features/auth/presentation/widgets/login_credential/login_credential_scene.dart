import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_opening_controls.dart';
import '../../../domain/credential_motion.dart';
import '../../../domain/login_credential_layout.dart';
import '../../../domain/login_credential_motion.dart';
import '../credential/credential_drag_message.dart';
import '../credential/credential_fade.dart';
import '../credential/credential_grip.dart';
import 'login_backdrop.dart';
import 'login_credential_face.dart';
import 'login_credential_painter.dart';
import 'login_credential_placement.dart';

/// Põe em cena o fundo, a credencial e o que vai em volta dela, na capa e com
/// os campos abertos. Os pedaços chegam prontos: a cada quadro só mudam de
/// lugar e de opacidade.
class LoginCredentialScene extends StatelessWidget {
  const LoginCredentialScene({
    super.key,
    required this.controller,
    required this.scroll,
    required this.layout,
    required this.face,
    required this.keyboard,
    required this.isBusy,
    required this.isGone,
    required this.cover,
    required this.fields,
    required this.submit,
    required this.onDragged,
    required this.onRelease,
    required this.onBack,
  });

  final LoginCredentialController controller;
  final ScrollController scroll;
  final LoginCredentialLayout layout;
  final LoginCredentialFace face;

  /// A altura do teclado.
  final double keyboard;

  /// Nada se mexe com a mão enquanto o login não volta.
  final bool isBusy;

  /// A credencial já saiu daqui, por cima da troca de tela.
  final bool isGone;

  final Widget cover;
  final Widget fields;
  final Widget submit;
  final VoidCallback onDragged;
  final void Function({required bool cancelled}) onRelease;
  final VoidCallback onBack;

  LoginCredentialMotion get _motion => controller.motion;
  bool get _isOpen => _motion.isOpen;

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height - keyboard;
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: LoginBackdrop(
            controller: controller,
            layout: layout,
            tones: face.tones,
          ),
        ),
        if (!isGone)
          IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: LoginCredentialPainter(
                  controller: controller,
                  scroll: scroll,
                  layout: layout,
                  face: face,
                ),
              ),
            ),
          ),
        // Por cima da peça: com pouco espaço, a sombra dela cairia no texto.
        Positioned.fromRect(rect: layout.footer, child: _cover()),
        Positioned(
          left: layout.footer.left,
          width: layout.footer.width,
          top: layout.footer.top,
          child: _dragMessage(),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: height,
          child: Offstage(offstage: isGone, child: _form(height)),
        ),
        if (layout.isSideBySide)
          Positioned.fromRect(
            rect: layout.submit.shift(
              Offset(0, _besideKeyboard(height) - layout.submit.top),
            ),
            child: _submit(),
          ),
        if (!_isOpen && !isGone)
          Positioned.fromRect(
            rect: layout.rectOf(layout.cover),
            child: CredentialGrip(
              controller: controller,
              semanticLabel: 'Credencial de entrada, por preencher',
              isEnabled: !isBusy,
              onDragged: onDragged,
              onRelease: onRelease,
            ),
          ),
        if (layout.isSideBySide) _back(),
      ],
    );
  }

  /// Deitado, o botão fica no meio do que o teclado deixou.
  double _besideKeyboard(double height) => math.max(
        layout.submit.top,
        (height - LoginCredentialLayout.submitHeight) / 2,
      );

  Widget _cover() => CredentialFade(
        controller: controller,
        isLive: () => !_isOpen && !isGone,
        opacity: () => isGone
            ? 0
            : credentialUnit(1 - _motion.aimRatio * 2.4) *
                credentialUnit(1 - _motion.openUnit * 3) *
                credentialUnit(1 - _motion.turn.abs() / 60),
        drop: () => math.max(0, _motion.pull) * 0.3 + _motion.openUnit * 40,
        child: cover,
      );

  Widget _dragMessage() => IgnorePointer(
        child: ListenableBuilder(
          listenable: controller,
          builder: (_, _) {
            final ratio = _isOpen ? 0.0 : _motion.aimRatio;
            final shown = credentialUnit((ratio - 0.38) * 3);
            if (shown <= 0) return const SizedBox.shrink();
            final isSignUp = _motion.aim == LoginCredentialRelease.signUp;
            return Transform.translate(
              offset: Offset(
                0,
                24 * (1 - credentialUnit(ratio)) + math.max(0, _motion.pull),
              ),
              child: Opacity(
                opacity: shown,
                child: CredentialDragMessage(
                  isArmed: _motion.isArmed,
                  tones: face.tones,
                  title: !_motion.isArmed
                      ? 'Mais um pouco'
                      : isSignUp
                          ? 'Solte para criar conta'
                          : 'Solte para preencher',
                  body: isSignUp
                      ? 'Do outro lado está a sua.'
                      : 'E-mail e senha, na própria credencial.',
                ),
              ),
            );
          },
        ),
      );

  /// Os campos moram no lugar deles com a peça de frente; na capa a mesma
  /// matriz da peça os leva junto com ela.
  Widget _form(double height) {
    final rect = layout.rectOf(layout.form);
    final fits = layout.formBottom <= height;
    return IgnorePointer(
      ignoring: !_isOpen,
      child: ExcludeFocus(
        excluding: !_isOpen,
        child: ExcludeSemantics(
          excluding: !_isOpen,
          child: SingleChildScrollView(
            controller: scroll,
            clipBehavior: Clip.none,
            physics: _isOpen && !fits
                ? const ClampingScrollPhysics()
                : const NeverScrollableScrollPhysics(),
            child: SizedBox(
              height: _isOpen ? math.max(height, layout.formBottom) : height,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fromRect(
                    rect: rect,
                    child: CredentialGrip(
                      controller: controller,
                      // Se os campos rolam, o dedo na peça rola.
                      isEnabled: _isOpen && fits && !isBusy,
                      onDragged: onDragged,
                      onRelease: onRelease,
                      child: ListenableBuilder(
                        listenable: controller,
                        builder: (_, child) => Visibility(
                          visible: !loginFacing(_motion.tilt).isBack,
                          maintainState: true,
                          child: Transform(
                            transform: loginFieldsMatrix(layout, _motion),
                            child: child,
                          ),
                        ),
                        child: RepaintBoundary(
                          child: FittedBox(
                            fit: BoxFit.fill,
                            clipBehavior: Clip.none,
                            child: fields,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (!layout.isSideBySide)
                    Positioned.fromRect(rect: layout.submit, child: _submit()),
                  // Rola com a peça: parado, taparia o que se escreve nela.
                  if (!layout.isSideBySide) _back(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _submit() => CredentialFade(
        controller: controller,
        isLive: () => _isOpen,
        opacity: () =>
            isGone ? 0 : credentialUnit(_motion.openUnit * 2 - 1),
        child: submit,
      );

  Widget _back() => Positioned(
        left: layout.back.dx,
        top: layout.back.dy,
        child: CredentialFade(
          controller: controller,
          isLive: () => _isOpen && !isBusy,
          opacity: () =>
              isGone ? 0 : credentialUnit(_motion.openUnit * 2 - 1),
          child: OnboardingIconButton(
            icon: Icons.arrow_back_rounded,
            label: 'Voltar',
            onPressed: onBack,
            tones: face.tones,
          ),
        ),
      );
}
