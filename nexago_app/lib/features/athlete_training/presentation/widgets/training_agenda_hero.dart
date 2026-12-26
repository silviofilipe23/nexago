import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../athlete/domain/athlete_home_now_logic.dart';
import '../../../professor_links/presentation/widgets/professor_links_ui.dart';
import '../../../professor_mode/domain/professor_lesson_plans.dart';
import '../../../professor_mode/presentation/lesson_plans/athlete_lesson_plan_pages.dart'
    show openAthleteLessonPlan;
import '../../domain/athlete_training.dart';
import '../../domain/training_agenda_month.dart';
import 'class_presence_widgets.dart';
import 'training_agenda_atoms.dart';
import 'training_widgets.dart';

/// Próximo treino do atleta na folha do dia: laranja cheio, hora grande e o
/// que a aula pede agora — os mesmos estados do card da Início
/// ([homeTrainingHeroStateOf]). Quem avisou que não vai vê o card na
/// superfície neutra.
class TrainingAgendaHero extends ConsumerStatefulWidget {
  const TrainingAgendaHero({
    super.key,
    required this.training,
    required this.now,
    this.plan,
  });

  final TrainingSession training;
  final DateTime now;

  /// Plano da aula publicado pelo professor, quando há.
  final LessonPlanView? plan;

  @override
  ConsumerState<TrainingAgendaHero> createState() => _TrainingAgendaHeroState();
}

class _TrainingAgendaHeroState extends ConsumerState<TrainingAgendaHero> {
  static const _ink = ProfessorLinksStyle.onBrand;

  bool _busy = false;

  Future<void> _going() async {
    setState(() => _busy = true);
    await confirmTrainingPresence(context, ref, widget.training);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final t = widget.training;
    final state = homeTrainingHeroStateOf(t, widget.now);
    // Falta avisada também chega pela chamada (e, no centro, pela resposta).
    final quiet =
        t.state == TrainingState.excused &&
        state != HomeTrainingHeroState.checkIn;
    final fg = quiet ? colors.onSurface : _ink;
    final end = trainingEndLabel(t);
    final title = trainingAgendaTitle(t);
    final place = t.placeLabel.isNotEmpty ? t.placeLabel : t.centerName;
    final line = [
      t.professorName.trim(),
      place,
    ].where((s) => s.isNotEmpty).join(' · ');
    final countdown = trainingCountdown(t, widget.now);
    final type = trainingTypeLabel(t);
    final tagged = type == 'Reposição' || type == 'Experimental';
    final origin = trainingOriginLabel(t.origin).toUpperCase();
    final caption = [
      if (tagged) type.toUpperCase() else origin,
      if (end != null) 'ATÉ $end',
    ].join(' · ');
    final plan = widget.plan;

    return AnimatedContainer(
      key: const Key('training-agenda-hero'),
      duration: agendaMotion(context),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: quiet ? agendaCardColor(colors) : AppColors.brand,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AgendaTap(
            key: const Key('training-agenda-hero-open'),
            label:
                'Próximo treino: $title, às ${t.startTime}, $countdown, '
                '${caption.toLowerCase()}, $line'
                '${t.locationChanged ? ', local diferente nesta aula' : ''}. '
                'Ver detalhes',
            onTap: () => openTraining(context, t),
            child: Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.topLeft,
                          child: Text(
                            t.startTime,
                            style: ProfessorLinksStyle.display(
                              54,
                              color: quiet ? colors.onSurfaceMuted : fg,
                            ).copyWith(letterSpacing: -2.7, height: 0.95),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 170),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.topRight,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                countdown,
                                style: ProfessorLinksStyle.display(
                                  18,
                                  color: fg,
                                ).copyWith(height: 1.4),
                              ),
                              Text(
                                caption,
                                style: ProfessorLinksStyle.mono(
                                  11,
                                  color: fg,
                                ).copyWith(letterSpacing: 0.4, height: 1.45),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: ProfessorLinksStyle.display(21, color: fg),
                            ),
                            if (line.isNotEmpty)
                              Text(
                                line,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.ui(
                                  fontSize: 14.5,
                                  height: 1.38,
                                  color: fg,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.chevron_right_rounded, size: 22, color: fg),
                    ],
                  ),
                  if (t.locationChanged) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          Icons.wrong_location_outlined,
                          size: 16,
                          color: fg,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'LOCAL DIFERENTE NESTA AULA',
                            style: ProfessorLinksStyle.mono(
                              11,
                              color: fg,
                            ).copyWith(letterSpacing: 0.4),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          ..._actions(context, colors, state, quiet),
          if (plan != null && plan.planVisible)
            AgendaTap(
              key: const Key('training-next-plan'),
              label: 'Ver plano da aula',
              onTap: () => openAthleteLessonPlan(context, plan.id),
              child: SizedBox(
                height: 48,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.assignment_outlined, size: 18, color: fg),
                    const SizedBox(width: 7),
                    Text(
                      'Ver plano da aula',
                      style: AppTypography.ui(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: fg,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            const SizedBox(height: 16),
        ],
      ),
    );
  }

  List<Widget> _actions(
    BuildContext context,
    AppThemeColors colors,
    HomeTrainingHeroState state,
    bool quiet,
  ) {
    final t = widget.training;
    void notGoing() => showTrainingNotGoingSheet(context, t);
    final done = _status(AgendaGlyphShape.check, 'Presente', AppColors.win);
    final Widget? action = switch (state) {
      HomeTrainingHeroState.checkIn => AgendaPillButton(
        key: const Key('training-presence-checkin'),
        label: 'Fazer check-in',
        background: _ink,
        foreground: AppColors.onSurface,
        onTap: () => openTrainingCheckIn(context, t),
      ),
      HomeTrainingHeroState.checkedIn => done,
      HomeTrainingHeroState.awaitsResponse => Row(
        children: [
          Expanded(
            flex: 3,
            child: AgendaPillButton(
              key: const Key('training-presence-confirm'),
              label: 'Vou',
              loading: _busy,
              background: _ink,
              foreground: AppColors.onSurface,
              onTap: _going,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: AgendaPillButton(
              key: const Key('training-presence-not-going'),
              label: 'Não vou',
              background: _ink.withValues(alpha: 0.14),
              foreground: _ink,
              onTap: _busy ? null : notGoing,
            ),
          ),
        ],
      ),
      HomeTrainingHeroState.going => _status(
        AgendaGlyphShape.check,
        'Você vai',
        AppColors.win,
        action: 'Mudar',
        actionKey: 'training-presence-not-going',
        onAction: notGoing,
      ),
      // Mudou de ideia: "Vou" volta a valer.
      HomeTrainingHeroState.notGoing => _status(
        AgendaGlyphShape.ring,
        'Falta avisada',
        colors.pending,
        quiet: true,
        action: 'Vou',
        actionKey: 'training-presence-confirm',
        onAction: _going,
      ),
      HomeTrainingHeroState.awaitingConfirmation => _status(
        AgendaGlyphShape.clock,
        'Aguardando confirmação',
        AppColors.pending,
      ),
      HomeTrainingHeroState.scheduled => switch (t.state) {
        TrainingState.excused => _status(
          AgendaGlyphShape.ring,
          'Falta avisada',
          colors.pending,
          quiet: true,
        ),
        TrainingState.present => done,
        _ when trainingStateLabel(t) == 'CONFIRMADA' => _status(
          AgendaGlyphShape.check,
          'Confirmada',
          AppColors.win,
        ),
        _ => null,
      },
    };
    return action == null ? const [] : [const SizedBox(height: 13), action];
  }

  /// Barra com a resposta que ficou e, quando dá, como mudar.
  Widget _status(
    AgendaGlyphShape shape,
    String label,
    Color tone, {
    bool quiet = false,
    String? action,
    String? actionKey,
    VoidCallback? onAction,
  }) {
    final onBar = quiet ? context.themeColors.onSurface : AppColors.onSurface;
    return Container(
      key: const Key('training-agenda-hero-status'),
      height: 50,
      padding: const EdgeInsets.only(left: 18, right: 4),
      decoration: BoxDecoration(
        color: quiet ? tone.withValues(alpha: 0.14) : _ink,
        borderRadius: BorderRadius.circular(25),
      ),
      child: Row(
        children: [
          AgendaGlyph(shape, size: 18, color: tone),
          const SizedBox(width: 9),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.ui(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: tone,
                ),
              ),
            ),
          ),
          if (action != null)
            AgendaTap(
              key: Key(actionKey!),
              label: action == 'Mudar' ? 'Mudar resposta' : action,
              onTap: _busy ? null : onAction,
              child: Container(
                height: 44,
                constraints: const BoxConstraints(minWidth: 56),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                child: _busy
                    ? SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: onBar,
                        ),
                      )
                    : Text(
                        action,
                        style: AppTypography.ui(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: onBar,
                        ),
                      ),
              ),
            ),
        ],
      ),
    );
  }
}
