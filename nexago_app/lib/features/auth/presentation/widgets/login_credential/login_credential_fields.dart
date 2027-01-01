import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_credential_tones.dart';
import '../../../../athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_opening_controls.dart';
import '../../../domain/credential_motion.dart';
import '../../../domain/login_credential_shape.dart';
import '../auth_loading_credential/credential_name.dart';
import '../credential/credential_fade.dart';
import 'login_credential_face.dart';
import 'login_credential_painter.dart';
import 'login_credential_written.dart';

/// Os recados da peça. Falha é o que não é culpa de campo nenhum: rede, conta
/// desativada, tentativas demais.
typedef LoginMessages = ({String? email, String? password, String? failure});

/// O que se escreve e se toca na credencial do login, em pontos dela: dois
/// campos de verdade em cima das linhas desenhadas.
class LoginCredentialFields extends StatelessWidget {
  const LoginCredentialFields({
    super.key,
    required this.controller,
    required this.shape,
    required this.tones,
    required this.marks,
    required this.messages,
    required this.scale,
    required this.reach,
    required this.email,
    required this.password,
    required this.emailFocus,
    required this.passwordFocus,
    required this.onSubmit,
    required this.onTogglePassword,
    required this.onForgotPassword,
  });

  final LoginCredentialController controller;
  final LoginCredentialShape shape;
  final OnboardingCredentialTones tones;
  final LoginCredentialMarks marks;
  final LoginMessages messages;

  /// Pontos de tela por ponto da peça: o alvo do toque não encolhe com ela.
  final double scale;

  /// Da linha da senha até o fim do botão Entrar, em pontos da peça: escrever a
  /// senha rola os dois para a vista.
  final double reach;

  final TextEditingController email;
  final TextEditingController password;
  final FocusNode emailFocus;
  final FocusNode passwordFocus;
  final VoidCallback onSubmit;

  /// Nulos: travados, e fora da peça.
  final VoidCallback? onTogglePassword;
  final VoidCallback? onForgotPassword;

  static const double _minTarget = 48;
  static const double _fieldReach = 24;

  double _target(double designed) => math.max(designed, _minTarget / scale);

  @override
  Widget build(BuildContext context) {
    final target = _target(LoginCredentialShape.eyeSide);
    return SizedBox(
      width: LoginCredentialShape.width,
      height: shape.height,
      child: Material(
        type: MaterialType.transparency,
        child: _pieces(context, target),
      ),
    );
  }

  Widget _pieces(BuildContext context, double target) => Stack(
        children: [
          Positioned.fill(
            child: LoginCredentialWritten(
              shape: shape,
              tones: tones,
              marks: marks,
            ),
          ),
          Positioned.fromRect(
            rect: shape.emailLabel.expandToInclude(shape.emailInput),
            child: _emailField(context),
          ),
          Positioned.fromRect(
            rect: shape.passwordLabel.expandToInclude(shape.passwordInput),
            child: _passwordField(context),
          ),
          Positioned.fromRect(
            rect: Rect.fromCenter(
              center: shape.eye.center,
              width: target,
              height: target,
            ),
            child: _onlyOpen(context, _eye()),
          ),
          Positioned.fromRect(
            rect: shape.emailNote,
            child: _note(messages.email),
          ),
          Positioned.fromRect(
            rect: shape.note,
            child: messages.password != null
                ? _note(messages.password)
                : _note(messages.failure, hasIcon: true),
          ),
          Positioned(
            left: 0,
            bottom: 0,
            height: _target(shape.forgot.height),
            child: _onlyOpen(context, _forgot()),
          ),
        ],
      );

  Widget _emailField(BuildContext context) => Semantics(
        label: 'E-mail',
        child: TextField(
          controller: email,
          focusNode: emailFocus,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.username, AutofillHints.email],
          autocorrect: false,
          enableSuggestions: false,
          style: loginInputStyle(tones),
          cursorColor: AppColors.brand,
          scrollPadding: const EdgeInsets.all(_fieldReach),
          onSubmitted: (_) => passwordFocus.requestFocus(),
          // O padrão tiraria o foco antes: o teclado desceria e subiria.
          onEditingComplete: () {},
          decoration: _decoration(context),
        ),
      );

  Widget _passwordField(BuildContext context) => Semantics(
        label: 'Senha',
        child: ListenableBuilder(
          listenable: password,
          builder: (context, _) => TextField(
            controller: password,
            focusNode: passwordFocus,
            obscureText: marks.isPunched,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.password],
            autocorrect: false,
            enableSuggestions: false,
            style:
                marks.isPunched ? _holeStyle(context) : loginInputStyle(tones),
            // A linha tem a mesma altura com a senha furada ou escrita.
            strutStyle: StrutStyle.fromTextStyle(
              loginInputStyle(tones),
              forceStrutHeight: true,
            ),
            cursorColor: AppColors.brand,
            cursorHeight: loginInputLineOf(loginLetterOf(context)),
            scrollPadding: EdgeInsets.fromLTRB(
              _fieldReach,
              _fieldReach,
              _fieldReach,
              reach,
            ),
            onSubmitted: (_) => onSubmit(),
            // Com o foco na senha o teclado fica: se ela for recusada, é aqui
            // que a pessoa volta a escrever.
            onEditingComplete: () {},
            decoration: _decoration(context),
          ),
        ),
      );

  static const double _specksSize = 1;

  /// Quem se vê são os furos, desenhados na peça. O texto fica invisível e com o
  /// passo deles, para o cursor e a seleção caírem no furo certo.
  TextStyle _holeStyle(BuildContext context) {
    const style = TextStyle(
      fontFamily: AppTypography.fontFamily,
      fontSize: _specksSize,
      letterSpacing: 0,
      color: Colors.transparent,
    );
    final step = LoginPasswordHoles.of(
      password.text.characters.length,
      width: shape.passwordInput.width,
    ).step;
    return style.copyWith(
      letterSpacing: step -
          credentialTextWidth(_bullet, style) *
              MediaQuery.textScalerOf(context).scale(_specksSize),
    );
  }

  static const String _bullet = '•';

  /// O campo ocupa também o rótulo: tocar em qualquer um dos dois escreve.
  InputDecoration _decoration(BuildContext context) {
    final line = loginInputLineOf(loginLetterOf(context));
    final around = math.max(0.0, (shape.emailInput.height - line) / 2);
    return InputDecoration(
      isDense: true,
      filled: false,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      contentPadding: EdgeInsets.only(
        top: shape.passwordInput.top - shape.passwordLabel.top + around,
        bottom: around,
      ),
    );
  }

  /// Na capa eles não fazem nada, então não aparecem; travados, também não.
  Widget _onlyOpen(BuildContext context, Widget child) => CredentialFade(
        controller: controller,
        opacity: () => credentialUnit(controller.motion.openUnit * 2 - 1),
        isLive: () => controller.motion.isOpen,
        child: AnimatedOpacity(
          opacity: onForgotPassword == null ? 0 : 1,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : AppMotion.fast,
          child: child,
        ),
      );

  Widget _eye() => IconButton(
        onPressed: onTogglePassword,
        padding: EdgeInsets.zero,
        tooltip: marks.isPunched ? 'Mostrar senha' : 'Ocultar senha',
        icon: Icon(
          marks.isPunched
              ? Icons.visibility_outlined
              : Icons.visibility_off_outlined,
          size: 21,
          color: tones.palette.textSoft,
        ),
      );

  Widget _note(String? message, {bool hasIcon = false}) {
    if (message == null) return const SizedBox.shrink();
    return Semantics(
      liveRegion: true,
      child: Text.rich(
        TextSpan(
          children: [
            if (hasIcon)
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Padding(
                  padding: const EdgeInsets.only(right: 5),
                  child: Icon(
                    Icons.error_outline_rounded,
                    size: 15,
                    color: tones.danger,
                  ),
                ),
              ),
            TextSpan(text: message),
          ],
        ),
        style: loginNoteStyle(tones.danger),
      ),
    );
  }

  Widget _forgot() => Semantics(
        button: true,
        enabled: onForgotPassword != null,
        child: InkWell(
          onTap: onForgotPassword,
          borderRadius: const BorderRadius.only(
            bottomLeft: Radius.circular(LoginCredentialShape.radius),
          ),
          child: Padding(
            padding: const EdgeInsets.only(
              left: LoginCredentialShape.inset,
              right: LoginCredentialShape.inset,
              bottom: 6,
            ),
            child: Center(
              widthFactor: 1,
              child: Text(
                'Esqueceu a senha?',
                style: AppTypography.soraRegular(
                  fontSize: onboardingTextSize(14),
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                  color: tones.palette.text,
                ),
              ),
            ),
          ),
        ),
      );
}
