import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_credential_tones.dart';
import '../../../../athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_opening_controls.dart';
import 'login_credential_painter.dart';
import 'login_google_mark.dart';

const String _title = 'Quem vai jogar?';
const String _body = 'Preencha a credencial para entrar.';

/// Falha do Google sem tradução. É também o maior recado que toma o lugar da
/// frase.
const String kLoginGoogleFailure =
    'Não foi possível entrar com Google. Tente novamente.';

const double _titleLine = 44 / 38;
const double _titleGap = 6;
const double _actionsGap = 10;
const double _actionHeight = OnboardingPrimaryButton.height;

TextStyle _titleStyle(double size, [Color? color]) => AppTypography.soraRegular(
      fontSize: size,
      height: _titleLine,
      fontWeight: FontWeight.w800,
      letterSpacing: size * -0.034,
      color: color,
    );

TextStyle _bodyStyle([Color? color]) => AppTypography.ui(
      fontSize: onboardingTextSize(16),
      height: 23 / 16,
      color: color,
    );

/// Os tamanhos da capa nesta tela e nesta letra: a credencial ocupa o que
/// sobra, então a altura precisa ser sabida antes.
@immutable
class LoginCoverMetrics {
  const LoginCoverMetrics._({
    required this.titleSize,
    required this.buttonGap,
    required this.stacksActions,
    required this.bodyScaler,
    required this.height,
  });

  factory LoginCoverMetrics.of(
    BuildContext context, {
    required double width,
    required bool isShort,
  }) {
    final scaler = MediaQuery.textScalerOf(context);
    final inner = math.max(1.0, width - 2 * sideInset);
    Size measure(String text, TextStyle style, TextScaler scaler, double max) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout(maxWidth: max);
      final size = painter.size;
      painter.dispose();
      return size;
    }

    final wanted = scaler.scale(onboardingTextSize(isShort ? 32 : 38));
    // O título não quebra: na letra grande ele para na largura.
    final widest = measure(
      _title,
      _titleStyle(wanted),
      TextScaler.noScaling,
      double.infinity,
    ).width;
    final titleSize = math.min(wanted, wanted * inner / widest);
    // Na tela curta a falha precisa caber junto com os três botões.
    final bodyScaler =
        isShort ? scaler.clamp(maxScaleFactor: _shortMaxLetter) : scaler;
    final bodyHeight = [
      for (final text in const [_body, kLoginGoogleFailure])
        measure(text, _bodyStyle(), bodyScaler, inner).height,
    ].reduce(math.max);
    final letter = scaler.scale(onboardingTextSize(16)) / 16;
    final stacksActions = inner < _rowWidth * letter;
    final buttonGap = isShort ? 12.0 : 22.0;
    return LoginCoverMetrics._(
      titleSize: titleSize,
      buttonGap: buttonGap,
      stacksActions: stacksActions,
      bodyScaler: bodyScaler,
      height: titleSize * _titleLine +
          _titleGap +
          bodyHeight +
          buttonGap +
          (stacksActions ? 3 : 2) * (_actionHeight + _actionsGap) -
          _actionsGap,
    );
  }

  static const double sideInset = 24;

  /// Com menos que isto os dois botões de baixo não cabem lado a lado.
  static const double _rowWidth = 318;
  static const double _shortMaxLetter = 1.2;

  final double titleSize;
  final double buttonGap;
  final bool stacksActions;
  final TextScaler bodyScaler;
  final double height;
}

/// O que a capa diz embaixo da credencial, e os botões que fazem o mesmo que os
/// gestos dela.
class LoginCoverPanel extends StatelessWidget {
  const LoginCoverPanel({
    super.key,
    required this.controller,
    required this.metrics,
    required this.tones,
    required this.failure,
    required this.isGoogleBusy,
    required this.onOpen,
    required this.onGoogle,
    required this.onSignUp,
  });

  final LoginCredentialController controller;
  final LoginCoverMetrics metrics;
  final OnboardingCredentialTones tones;

  /// O que deu errado, no lugar da frase.
  final String? failure;
  final bool isGoogleBusy;

  /// Nulos: travados.
  final VoidCallback? onOpen;
  final VoidCallback? onGoogle;
  final VoidCallback? onSignUp;

  static const double _titleAfterMs = 300;
  static const double _bodyAfterMs = 360;
  static const double _actionsAfterMs = 420;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: LoginCoverMetrics.sideInset,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              // Do tamanho do texto: a falha de uma linha não desce o título.
              child: Align(
                alignment: Alignment.topLeft,
                child: SingleChildScrollView(
                  // Com a letra grande a falha pode nascer fora da vista.
                  reverse: failure != null,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _enters(_titleAfterMs, _heading()),
                      const SizedBox(height: _titleGap),
                      _enters(_bodyAfterMs, _message(context)),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(height: metrics.buttonGap),
            _enters(_actionsAfterMs, _actions()),
          ],
        ),
      );

  Widget _enters(double after, Widget child) => OnboardingEntrance(
        controller: controller,
        progress: () => controller.motion.introduced(after),
        child: child,
      );

  Widget _heading() => Semantics(
        header: true,
        child: Text(
          _title,
          maxLines: 1,
          softWrap: false,
          textScaler: TextScaler.noScaling,
          style: _titleStyle(metrics.titleSize, tones.palette.text),
        ),
      );

  Widget _message(BuildContext context) {
    final failure = this.failure;
    return AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : AppMotion.fast,
      layoutBuilder: (current, previous) => Stack(
        children: [...previous, ?current],
      ),
      child: Semantics(
        key: ValueKey(failure),
        liveRegion: failure != null,
        child: Text(
          failure ?? _body,
          textScaler: metrics.bodyScaler,
          style: _bodyStyle(
            failure == null ? tones.palette.textSoft : tones.danger,
          ).copyWith(fontWeight: failure == null ? null : FontWeight.w600),
        ),
      ),
    );
  }

  Widget _actions() {
    final google = LoginSecondaryButton(
      label: 'Continuar com Google',
      icon: const LoginGoogleMark(),
      tones: tones,
      isBusy: isGoogleBusy,
      onPressed: onGoogle,
    );
    final signUp = LoginSecondaryButton(
      label: 'Criar conta',
      tones: tones,
      onPressed: onSignUp,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OnboardingPrimaryButton(
          label: 'Entrar com e-mail',
          onPressed: onOpen,
          tones: tones,
        ),
        const SizedBox(height: _actionsGap),
        if (metrics.stacksActions) ...[
          google,
          const SizedBox(height: _actionsGap),
          signUp,
        ] else
          Row(
            children: [
              Expanded(flex: 100, child: google),
              const SizedBox(width: _actionsGap),
              Expanded(flex: 58, child: signUp),
            ],
          ),
      ],
    );
  }
}

/// Os outros caminhos da capa: escuros, para o laranja ser um só.
class LoginSecondaryButton extends StatelessWidget {
  const LoginSecondaryButton({
    super.key,
    required this.label,
    required this.tones,
    required this.onPressed,
    this.icon,
    this.isBusy = false,
  });

  final String label;
  final OnboardingCredentialTones tones;

  /// Nulo: travado.
  final VoidCallback? onPressed;
  final Widget? icon;
  final bool isBusy;

  @override
  Widget build(BuildContext context) => OnboardingPressable(
        builder: (onPressedChanged) => SizedBox(
          height: _actionHeight,
          child: Semantics(
            button: true,
            enabled: onPressed != null,
            child: Material(
              color: tones.field,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: tones.fieldLine),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onPressed,
                onHighlightChanged: onPressedChanged,
                splashFactory: NoSplash.splashFactory,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: _content(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  Widget _content() {
    final icon = isBusy
        ? SizedBox.square(
            dimension: 19,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: tones.palette.text,
              semanticsLabel: 'Entrando',
            ),
          )
        : this.icon;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[icon, const SizedBox(width: 9)],
        Text(
          label,
          style: AppTypography.soraRegular(
            fontSize: onboardingTextSize(14.5),
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
            color: onPressed == null && !isBusy
                ? tones.disabledText
                : tones.palette.text,
          ),
        ),
      ],
    );
  }
}
