import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../auth/domain/credential_motion.dart';
import '../../../domain/onboarding_credential_layout.dart';
import '../../../domain/onboarding_credential_motion.dart';
import 'onboarding_credential_controller.dart';
import 'onboarding_credential_face.dart';
import 'onboarding_credential_handle.dart';
import 'onboarding_credential_painter.dart';
import 'onboarding_opening_backdrop.dart';
import 'onboarding_opening_controls.dart';
import 'onboarding_welcome_panel.dart';

/// Põe em cena o fundo, a credencial e o texto de cada tela, no tempo do
/// relógio dela. Os painéis chegam prontos: a cada quadro só mudam de lugar e
/// opacidade.
class OnboardingOpeningScene extends StatelessWidget {
  const OnboardingOpeningScene({
    super.key,
    required this.controller,
    required this.layout,
    required this.face,
    required this.welcome,
    required this.step,
    required this.onDragged,
    required this.onRelease,
    required this.onSignOut,
  });

  final OnboardingCredentialController controller;
  final OnboardingCredentialLayout layout;
  final OnboardingCredentialFace face;
  final Widget welcome;
  final Widget step;
  final VoidCallback onDragged;
  final void Function({required bool cancelled}) onRelease;
  final VoidCallback onSignOut;

  OnboardingCredentialMotion get _motion => controller.motion;

  bool get _isStep => _motion.stage == OnboardingOpeningStage.primarySport;

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(
            painter: OnboardingOpeningBackdropPainter(
              controller: controller,
              layout: layout,
              tones: face.tones,
            ),
          ),
        ),
        Positioned.fromRect(rect: layout.footer, child: _welcome()),
        Positioned.fromRect(rect: layout.pullHint, child: _pullMessage()),
        Positioned.fromRect(rect: layout.panel, child: _step()),
        IgnorePointer(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: OnboardingCredentialPainter(
                controller: controller,
                layout: layout,
                face: face,
              ),
            ),
          ),
        ),
        if (!layout.isSideBySide) _topShade(padding.top),
        _handle(),
        Positioned(
          top: math.max(padding.top, 12),
          right: padding.right + 16,
          child: _signOut(),
        ),
      ],
    );
  }

  /// [opacity] a cada quadro; em zero o filho sai da árvore, e só recebe toque
  /// na tela dele.
  Widget _faded({
    required double Function() opacity,
    required bool Function() isLive,
    double Function()? drop,
    required Widget child,
  }) =>
      ListenableBuilder(
        listenable: controller,
        builder: (_, child) {
          final shown = opacity();
          if (shown < 0.02) return const SizedBox.shrink();
          return IgnorePointer(
            ignoring: !isLive(),
            child: ExcludeSemantics(
              excluding: !isLive(),
              child: Transform.translate(
                offset: Offset(0, drop?.call() ?? 0),
                child: Opacity(opacity: shown, child: child),
              ),
            ),
          );
        },
        child: child,
      );

  Widget _welcome() => _faded(
        isLive: () => !_isStep,
        opacity: () =>
            credentialUnit(1 - _motion.pullRatio * 2.4) *
            credentialUnit(1 - _motion.travelUnit * 3),
        drop: () =>
            (_motion.pull > 0 ? _motion.pull * 0.3 : 0) *
                (1 - _motion.travelUnit) +
            _motion.travelUnit * 40,
        child: welcome,
      );

  Widget _step() => _faded(
        isLive: () => _isStep,
        // Quem volta vê o passo sair; quem entra o vê chegar item a item.
        opacity: () => _isStep ? 1 : credentialUnit(_motion.travelUnit * 3 - 2),
        child: step,
      );

  Widget _signOut() => _faded(
        isLive: () => !_isStep,
        opacity: () => credentialUnit((1 - 2 * _motion.travelUnit) * 1.4),
        child: OnboardingIconButton(
          icon: Icons.logout_rounded,
          label: 'Sair',
          onPressed: onSignOut,
          tones: face.tones,
        ),
      );

  Widget _pullMessage() => IgnorePointer(
        child: ListenableBuilder(
          listenable: controller,
          builder: (_, _) {
            final ratio = _motion.pullRatio;
            final shown = credentialUnit((ratio - 0.38) * 3) *
                credentialUnit(1 - _motion.travelUnit * 5);
            if (shown <= 0) return const SizedBox.shrink();
            return Transform.translate(
              offset: Offset(0, 24 * (1 - credentialUnit(ratio))),
              child: Opacity(
                opacity: shown,
                child: OnboardingPullMessage(
                  isArmed: _motion.isArmed || _isStep,
                  tones: face.tones,
                ),
              ),
            );
          },
        ),
      );

  /// O relógio do aparelho por cima da faixa.
  Widget _topShade(double top) => Positioned(
        left: 0,
        right: 0,
        top: 0,
        height: top + 7,
        child: IgnorePointer(
          child: ListenableBuilder(
            listenable: controller,
            builder: (_, child) =>
                Opacity(opacity: _motion.travelUnit, child: child),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    face.tones.veil.withValues(alpha: 0.85),
                    face.tones.veil.withValues(alpha: 0.5),
                    face.tones.veil.withValues(alpha: 0),
                  ],
                  stops: const [0, 0.6, 1],
                ),
              ),
            ),
          ),
        ),
      );

  Widget _handle() => ListenableBuilder(
        listenable: controller,
        builder: (_, child) => Positioned.fromRect(
          rect: layout.rectOf(_isStep ? layout.step : layout.welcome),
          child: child ?? const SizedBox.shrink(),
        ),
        child: OnboardingCredentialHandle(
          controller: controller,
          semanticLabel: face.content.semanticLabel,
          onDragged: onDragged,
          onRelease: onRelease,
        ),
      );
}
