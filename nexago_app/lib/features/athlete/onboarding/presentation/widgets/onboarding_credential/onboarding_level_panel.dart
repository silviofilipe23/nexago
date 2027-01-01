import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/athlete_onboarding_draft.dart';
import '../../../domain/athlete_onboarding_options.dart';
import '../../../domain/onboarding_credential_motion.dart';
import 'onboarding_credential_controller.dart';
import 'onboarding_credential_tones.dart';
import 'onboarding_level_rung.dart';
import 'onboarding_opening_controls.dart';
import 'onboarding_scroll_fade.dart';
import 'onboarding_step_actions.dart';
import 'onboarding_step_header.dart';

/// O passo 2: a escada de níveis, embaixo da mesma faixa do passo 1.
class OnboardingLevelPanel extends StatelessWidget {
  const OnboardingLevelPanel({
    super.key,
    required this.controller,
    required this.tones,
    required this.sportLabel,
    required this.selectedLevel,
    required this.onSelected,
    required this.onBack,
    required this.onSignOut,
    required this.onContinue,
  });

  final OnboardingCredentialController controller;
  final OnboardingCredentialTones tones;
  final String? sportLabel;
  final String? selectedLevel;
  final ValueChanged<String> onSelected;
  final VoidCallback onBack;
  final VoidCallback onSignOut;
  final VoidCallback onContinue;

  static const double _side = OnboardingStepActions.side;
  static const double _bottomRoom = 10;
  static const double _actionsGap = 7;
  static const double _ladderGap = 16;

  /// O respiro de um degrau, de cada lado do texto.
  static const double _tightest = 6;
  static const double _loosest = 17;

  static const double _headerAfterMs = 200;
  static const double _ladderAfterMs = 220;
  static const double _rungEveryMs = 35;
  static const double _actionsAfterMs = 340;

  static const List<OnboardingLevelOption> _levels =
      AthleteOnboardingOptions.levels;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Expanded(child: LayoutBuilder(builder: _content)),
          const SizedBox(height: _actionsGap),
          _enters(
            _actionsAfterMs,
            OnboardingStepActions(
              tones: tones,
              label: 'Continuar',
              onPressed: selectedLevel == null ? null : onContinue,
              onBack: onBack,
            ),
          ),
        ],
      );

  Widget _content(BuildContext context, BoxConstraints constraints) {
    final sport = sportLabel ?? 'esporte';
    final grown = MediaQuery.textScalerOf(context).scale(100) / 90;
    final isTight = constraints.maxHeight < 500;
    final top = isTight ? 14.0 : 24.0;
    final written = _levels
        .map(
          (level) => OnboardingLevelRung.textHeightOf(
            context,
            level,
            constraints.maxWidth - 2 * _side,
          ),
        )
        .fold<double>(0, (sum, height) => sum + height);
    final free = constraints.maxHeight -
        top -
        OnboardingCredentialStepHeader.height * grown -
        _ladderGap -
        _bottomRoom -
        written;
    final inset = math.max(
      _tightest,
      math.min(_loosest, free / _levels.length / 2),
    );
    final chosen = _levels.indexWhere((level) => level.label == selectedLevel);
    return OnboardingScrollFade(
      bottom: _bottomRoom,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(_side, top, _side, _bottomRoom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _enters(
              _headerAfterMs,
              OnboardingCredentialStepHeader(
                step: AthleteOnboardingStep.level,
                title: 'Seu nível no $sport?',
                highlight: sport,
                subtitle: 'Garante partidas e torneios no seu nível.',
                tones: tones,
                onSignOut: onSignOut,
              ),
            ),
            const SizedBox(height: _ladderGap),
            for (final (index, option) in _levels.indexed)
              _enters(
                _ladderAfterMs + index * _rungEveryMs,
                OnboardingLevelRung(
                  option: option,
                  index: index,
                  count: _levels.length,
                  isSelected: index == chosen,
                  isClimbed: index <= chosen,
                  inset: inset,
                  tones: tones,
                  onTap: () => onSelected(option.label),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _enters(double after, Widget child) => OnboardingEntrance(
        controller: controller,
        progress: () =>
            controller.motion.enteredOn(OnboardingOpeningStage.level, after),
        child: child,
      );
}
