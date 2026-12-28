import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../tournaments/domain/registration_progress_logic.dart';
import '../../../domain/home_pile/home_pile_card.dart';
import 'home_pile_body_layout.dart';
import 'home_pile_body_photo.dart';
import 'home_pile_body_plan.dart';
import 'home_pile_body_style.dart';

/// A inscrição que parou no meio: o torneio, a barra dos passos e o que falta.
HomePileBodyPlan homePileRegistrationPlan(
  HomePileRegistrationCard card,
  HomePileBodyContext body,
) {
  final progress = card.progress;
  final ink = HomePileInk.onPhoto(AppColors.pending);
  return HomePileBodyPlan(
    ink: ink,
    backdrop: HomePilePhoto(
      asset: HomePilePhotoAsset.trophy,
      surface: body.palette.surface,
      base: const Color(0xFF101013),
      solidFrom: 0.46,
      alignment: const Alignment(0, -0.6),
    ),
    slots: [
      _window,
      body.title(
        progress.tournamentName,
        color: ink.text,
        height: 74,
        minHeight: 30,
        maxHeight: 84,
        maxSize: 34,
      ),
      body.line(progress.categoryName, 16, ink.muted, gap: 2, drop: 2),
      HomePileSlot(
        height: 10,
        gap: 14,
        child: HomePileStepsBar(steps: progress.steps, ink: ink),
      ),
      HomePileSlot(
        height: body.metrics.line(16),
        gap: 8,
        drop: 3,
        child: _WhatIsMissing(progress: progress, ink: ink),
      ),
    ],
  );
}

const _window = HomePileSlot(
  height: 74,
  minHeight: 0,
  maxHeight: 130,
  drop: 1,
  child: SizedBox.shrink(),
);

class _WhatIsMissing extends StatelessWidget {
  const _WhatIsMissing({required this.progress, required this.ink});

  final RegistrationProgress progress;
  final HomePileInk ink;

  @override
  Widget build(BuildContext context) => HomePileSplitLine(
    leading: HomePileLine(
      progress.pendingLabel,
      style: homePileText(16, ink.text, weight: FontWeight.w700),
    ),
    trailing: Text(
      'Passo ${progress.currentStep} de ${progress.totalSteps}',
      style: homePileText(14, ink.accent, line: 14 * 1.2),
    ),
  );
}

/// Um traço por passo: verde o que já foi, amarelo pela metade o da vez.
class HomePileStepsBar extends StatelessWidget {
  const HomePileStepsBar({super.key, required this.steps, required this.ink});

  final List<RegistrationProgressStep> steps;
  final HomePileInk ink;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Row(
      spacing: 6,
      children: [
        for (final step in steps)
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(5),
                gradient: LinearGradient(
                  colors: _colorsOf(step.state),
                  stops: const [0.5, 0.5],
                ),
              ),
              child: const SizedBox.expand(),
            ),
          ),
      ],
    ),
  );

  List<Color> _colorsOf(RegistrationStepState state) => switch (state) {
    RegistrationStepState.done => const [AppColors.win, AppColors.win],
    RegistrationStepState.current => [AppColors.pending, ink.faint(0.18)],
    RegistrationStepState.todo => [ink.faint(0.18), ink.faint(0.18)],
  };
}
