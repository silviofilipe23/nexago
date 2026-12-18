import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/router/routes.dart';
import '../../../../athlete_training/domain/athlete_training.dart';
import '../../../../athlete_training/presentation/widgets/class_presence_widgets.dart';
import '../../../../professor_mode/domain/professor_lesson_plans.dart';
import '../../../../professor_mode/presentation/lesson_plans/athlete_lesson_plan_pages.dart'
    show openAthleteLessonPlan;
import '../../../domain/athlete_home_now_logic.dart';
import '../../../domain/athlete_profile_providers.dart';
import 'athlete_home_moment_card.dart' show athleteHomeMomentArt;
import 'athlete_home_now_hero.dart';

/// Próximo treino no "Agora": foto de dupla do esporte, dia e hora no topo,
/// o nome da aula em destaque, o professor e a presença. Os botões são o que
/// a aula pede agora ("Vou"/"Não vou", check-in, plano); o toque no card
/// abre os treinos.
class AthleteHomeTrainingHero extends ConsumerStatefulWidget {
  const AthleteHomeTrainingHero({
    super.key,
    required this.training,
    required this.now,
    this.plan,
    this.counterLabel,
  });

  final TrainingSession training;
  final DateTime now;

  /// Plano da aula publicado pelo professor, quando há.
  final LessonPlanView? plan;
  final String? counterLabel;

  @override
  ConsumerState<AthleteHomeTrainingHero> createState() =>
      _AthleteHomeTrainingHeroState();
}

class _AthleteHomeTrainingHeroState
    extends ConsumerState<AthleteHomeTrainingHero> {
  bool _busy = false;

  Future<void> _going() async {
    setState(() => _busy = true);
    await confirmTrainingPresence(context, ref, widget.training);
    if (mounted) setState(() => _busy = false);
  }

  void _openHub() => context.pushNamed(AppRouteNames.athleteTrainings);

  @override
  Widget build(BuildContext context) {
    final t = widget.training;
    final state = homeTrainingHeroStateOf(t, widget.now);
    final profile = ref.watch(athleteProfileProvider).valueOrNull;
    final day = homeNowDayLabel(t.startAt, widget.now);
    final professor =
        t.professorName.trim().isEmpty ? '' : 'Prof. ${t.professorName.trim()}';
    final line =
        [professor, t.arenaName.trim()].where((s) => s.isNotEmpty).join(' · ');
    final status = _statusOf(state, t);

    return AthleteHomeNowHeroFrame(
      key: const Key('athlete-training-home-entry'),
      backgroundAsset: athleteHomeMomentArt(
        profile?.primarySportFirestoreId ?? profile?.sport,
      ),
      backgroundAlignment: const Alignment(0, -0.3),
      counterLabel: widget.counterLabel,
      onTap: _openHub,
      semanticLabel: 'Treino: ${t.title}, $day às ${t.startTime}. '
          'Ver seus treinos',
      chip: AthleteHomeNowChip(label: '$day · ${t.startTime}'),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(homeTrainingEyebrow(t), style: kNowEyebrowStyle),
          const SizedBox(height: 6),
          Text(
            t.title.trim().isEmpty ? 'Treino' : t.title.trim(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: kNowTitleStyle,
          ),
          if (line.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              line,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: kNowLineStyle,
            ),
          ],
          if (status != null) ...[
            const SizedBox(height: 8),
            AthleteHomeNowStatusLine(
              key: const Key('home-training-status'),
              label: status.$1,
              color: status.$2,
            ),
          ],
          const SizedBox(height: 16),
          AthleteHomeNowActions(buttons: _buttons(state)),
        ],
      ),
    );
  }

  (String, Color)? _statusOf(HomeTrainingHeroState state, TrainingSession t) =>
      switch (state) {
        HomeTrainingHeroState.checkIn => ('Check-in aberto', kNowWin),
        HomeTrainingHeroState.checkedIn => ('Presente', kNowWin),
        HomeTrainingHeroState.awaitsResponse => (
            'Confirme sua presença',
            kNowPending,
          ),
        HomeTrainingHeroState.going => ('Você vai', kNowWin),
        HomeTrainingHeroState.notGoing => ('Você avisou que não vai', kNowLive),
        HomeTrainingHeroState.awaitingConfirmation => (
            'Aguardando confirmação',
            kNowPending,
          ),
        HomeTrainingHeroState.scheduled => trainingStateLabel(t) == 'CONFIRMADA'
            ? ('Confirmada', kNowWin)
            : null,
      };

  List<Widget> _buttons(HomeTrainingHeroState state) {
    final t = widget.training;
    final hub = AthleteHomeNowButton(
      key: const Key('training-next-primary'),
      label: 'Meus treinos',
      onPressed: _openHub,
      primary: false,
    );
    final plan = widget.plan;
    final planButton = plan != null && plan.planVisible
        ? AthleteHomeNowButton(
            key: const Key('training-next-plan'),
            label: 'Ver plano da aula',
            onPressed: () => openAthleteLessonPlan(context, plan.id),
          )
        : null;
    return switch (state) {
      HomeTrainingHeroState.checkIn => [
          AthleteHomeNowButton(
            key: const Key('training-presence-checkin'),
            label: 'Fazer check-in',
            onPressed: () => openTrainingCheckIn(context, t),
          ),
          hub,
        ],
      HomeTrainingHeroState.awaitsResponse => [
          AthleteHomeNowButton(
            key: const Key('training-presence-confirm'),
            label: 'Vou',
            loading: _busy,
            onPressed: _going,
          ),
          AthleteHomeNowButton(
            key: const Key('training-presence-not-going'),
            label: 'Não vou',
            primary: false,
            onPressed: () => showTrainingNotGoingSheet(context, t),
          ),
        ],
      // Mudou de ideia: "Vou" volta a valer.
      HomeTrainingHeroState.notGoing => [
          AthleteHomeNowButton(
            key: const Key('training-presence-confirm'),
            label: 'Vou',
            loading: _busy,
            onPressed: _going,
          ),
          hub,
        ],
      _ => [if (planButton != null) planButton, hub],
    };
  }
}
