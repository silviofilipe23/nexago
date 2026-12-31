import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../../core/theme/app_colors.dart';
import '../../../../../../core/theme/app_typography.dart';
import 'onboarding_credential_controller.dart';
import 'onboarding_credential_tones.dart';
import 'onboarding_opening_controls.dart';

/// Os tamanhos do texto das boas-vindas nesta tela e nesta letra: a peça ocupa
/// o que sobra, então a altura precisa ser sabida antes.
@immutable
class OnboardingWelcomeMetrics {
  const OnboardingWelcomeMetrics._({
    required this.titleSize,
    required this.height,
  });

  factory OnboardingWelcomeMetrics.of(
    BuildContext context, {
    required double width,
    required bool isShort,
  }) {
    final scaler = MediaQuery.textScalerOf(context);
    final inner = math.max(0.0, width - 2 * sideInset);
    final wanted = scaler.scale(onboardingTextSize(isShort ? 30 : 38));
    // O título não quebra no meio: na letra grande ele para na largura.
    final widest = _layout(
      _titleLines.first,
      _titleStyle(wanted),
      TextScaler.noScaling,
      double.infinity,
    ).width;
    final titleSize = math.min(wanted, wanted * inner / widest);
    return OnboardingWelcomeMetrics._(
      titleSize: titleSize,
      height: 2 * titleSize * _titleHeight +
          _titleGap +
          _layout(_body, _bodyStyle(), scaler, inner).height +
          _buttonGap +
          OnboardingPrimaryButton.height +
          _hintGap +
          _layout(_hint, _hintStyle(), scaler, double.infinity).height,
    );
  }

  static const double sideInset = 24;

  final double titleSize;
  final double height;

  static Size _layout(
    String text,
    TextStyle style,
    TextScaler scaler,
    double width,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      textScaler: scaler,
    )..layout(maxWidth: width);
    final size = painter.size;
    painter.dispose();
    return size;
  }
}

const List<String> _titleLines = ['Bem-vindo ao', 'nexaGO.'];
const String _body =
    'Personalize sua experiência esportiva em menos de 1 minuto.';
const String _hint = 'ou puxe a credencial para baixo';

const double _titleHeight = 41 / 38;
const double _titleGap = 13;
const double _buttonGap = 22;
const double _hintGap = 14;
const double _arrowSize = 17;
const double _arrowGap = 7;

TextStyle _titleStyle(double size, [Color? color]) => AppTypography.soraRegular(
      fontSize: size,
      height: _titleHeight,
      fontWeight: FontWeight.w800,
      letterSpacing: size * -0.034,
      color: color,
    );

TextStyle _bodyStyle([Color? color]) => AppTypography.ui(
      fontSize: onboardingTextSize(16),
      height: 23 / 16,
      color: color,
    );

TextStyle _hintStyle([Color? color]) => AppTypography.ui(
      fontSize: onboardingTextSize(13.5),
      height: 18 / 13.5,
      color: color,
    );

/// O que as boas-vindas dizem embaixo da peça, e o botão que faz o mesmo que
/// puxá-la.
class OnboardingWelcomePanel extends StatelessWidget {
  const OnboardingWelcomePanel({
    super.key,
    required this.controller,
    required this.metrics,
    required this.tones,
    required this.onStart,
  });

  final OnboardingCredentialController controller;
  final OnboardingWelcomeMetrics metrics;
  final OnboardingCredentialTones tones;
  final VoidCallback onStart;

  static const double _titleAfterMs = 480;
  static const double _bodyAfterMs = 540;
  static const double _actionAfterMs = 600;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: OnboardingWelcomeMetrics.sideInset,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _enters(_titleAfterMs, _title()),
                    const SizedBox(height: _titleGap),
                    _enters(
                      _bodyAfterMs,
                      Text(_body, style: _bodyStyle(tones.palette.textSoft)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: _buttonGap),
            _enters(
              _actionAfterMs,
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OnboardingPrimaryButton(
                    label: 'Começar',
                    onPressed: onStart,
                    tones: tones,
                  ),
                  const SizedBox(height: _hintGap),
                  _pullHint(),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _enters(double after, Widget child) => OnboardingEntrance(
        controller: controller,
        progress: () => controller.motion.introduced(after),
        child: child,
      );

  Widget _title() => Semantics(
        header: true,
        child: Text.rich(
          TextSpan(
            style: _titleStyle(metrics.titleSize, tones.palette.text),
            children: [
              TextSpan(text: '${_titleLines.first}\n'),
              TextSpan(
                text: _titleLines.last,
                style: const TextStyle(color: AppColors.brand),
              ),
            ],
          ),
          textScaler: TextScaler.noScaling,
        ),
      );

  Widget _pullHint() => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ListenableBuilder(
            listenable: controller,
            builder: (_, child) => Transform.translate(
              offset: Offset(0, 5 * controller.motion.hintNudge),
              child: child,
            ),
            child: Icon(
              Icons.arrow_downward_rounded,
              size: _arrowSize,
              color: tones.accentText,
            ),
          ),
          const SizedBox(width: _arrowGap),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(_hint, style: _hintStyle(tones.hintText)),
            ),
          ),
        ],
      );
}

/// O recado no lugar das boas-vindas enquanto a pessoa puxa.
class OnboardingPullMessage extends StatelessWidget {
  const OnboardingPullMessage({
    super.key,
    required this.isArmed,
    required this.tones,
  });

  /// Já passou do ponto: soltar começa.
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
                  isArmed ? 'Solte para começar' : 'Puxe mais um pouco',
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
                  'Primeiro, seu esporte principal.',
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
