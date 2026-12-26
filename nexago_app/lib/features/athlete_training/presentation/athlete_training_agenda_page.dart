import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/nexa_content_width.dart';
import '../../../core/layout/nexa_page_header.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/time/nexago_event_timezone.dart';
import '../../athlete/domain/agenda/athlete_agenda_providers.dart';
import '../../messages/application/messages_providers.dart';
import '../../professor_links/application/professor_links_providers.dart';
import '../../professor_links/presentation/widgets/professor_links_ui.dart';
import '../../professor_mode/application/professor_lesson_plans_providers.dart';
import '../../professor_mode/domain/professor_lesson_plans.dart';
import '../application/athlete_training_providers.dart';
import '../domain/athlete_training.dart';
import '../domain/training_agenda_month.dart';
import 'training_shell_page.dart';
import 'widgets/training_agenda_atoms.dart';
import 'widgets/training_agenda_day_widgets.dart';
import 'widgets/training_agenda_free_day.dart';
import 'widgets/training_agenda_hero.dart';
import 'widgets/training_agenda_month_widgets.dart';

/// O2 · Agenda de treinos ("Mês vivo") — o mês em cima, com a marca de cada
/// treino (particular, arena e centro), e a folha do dia escolhido embaixo.
class AthleteTrainingAgendaPage extends ConsumerStatefulWidget {
  const AthleteTrainingAgendaPage({super.key});

  @override
  ConsumerState<AthleteTrainingAgendaPage> createState() =>
      _AthleteTrainingAgendaPageState();
}

class _AthleteTrainingAgendaPageState
    extends ConsumerState<AthleteTrainingAgendaPage> {
  /// Dia escolhido; `null` = hoje (e acompanha a virada do dia).
  String? _day;
  bool _weekMode = false;
  TrainingOrigin? _origin;
  String? _expandedId;

  /// Muda quando a grade vira de página (outro mês, ou outra semana no modo
  /// Semana): ela entra nova em vez de deslizar linha a linha.
  int _gridPage = 0;

  /// Mantém o "em 3 h 12" em dia com a aba aberta.
  late final Timer _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  void _setWeekMode(bool week) {
    if (week != _weekMode) setState(() => _weekMode = week);
  }

  Future<void> _refresh() async {
    ref.invalidate(myClassAgendaProvider);
    refreshAthleteTrainingCenters(ref);
    await ref.read(myClassAgendaProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final now = ref.watch(professorLinksClockProvider)();
    final todayKey = nexagoEventDayKey(now);
    final window = trainingAgendaWindow(todayKey);
    final day = window.clamp(_day ?? todayKey);
    final month = agendaMonthOf(day);
    final months = window.months;

    final trainings = ref.watch(athleteTrainingsProvider);
    final all = trainingsInAgenda(trainings ?? const [], window);
    final origins = trainingOriginsOf(all);
    final origin = origins.length > 1 && origins.contains(_origin)
        ? _origin
        : null;
    final list = [
      for (final t in all)
        if (trainingMatchesOrigin(t, origin)) t,
    ];
    final week = trainingCalendarWeek(day);
    final period = _weekMode
        ? list.where((t) => week.contains(t.dateKey))
        : list.where((t) => agendaMonthOf(t.dateKey) == month);

    void goTo(String target) {
      final next = window.clamp(target);
      if (next == day) return;
      final turned = _weekMode
          ? !week.contains(next)
          : agendaMonthOf(next) != month;
      setState(() {
        _day = next == todayKey ? null : next;
        _expandedId = null;
        if (turned) _gridPage++;
      });
    }

    void goToMonth(String target) => goTo(
      trainingAgendaInitialDay(
        target,
        trainings: list,
        todayKey: todayKey,
        window: window,
      ),
    );

    /// Mês ou semana vizinha, ou `null` na ponta da janela.
    VoidCallback? turn(int step) {
      if (_weekMode) {
        final target = window.clamp(agendaShiftDay(day, 7 * step));
        return week.contains(target) ? null : () => goTo(target);
      }
      final i = months.indexOf(month) + step;
      return i < 0 || i >= months.length ? null : () => goToMonth(months[i]);
    }

    VoidCallback? turnDay(int step) {
      final target = agendaShiftDay(day, step);
      return window.contains(target) ? () => goTo(target) : null;
    }

    return Scaffold(
      backgroundColor: colors.canvas,
      body: NexaPageHeader(
        topGap: 4,
        padding: const EdgeInsets.fromLTRB(8, 0, 16, 2),
        header: NexaContentWidth(
          child: TrainingAgendaHeader(
            selectedDay: day,
            months: months,
            weekMode: _weekMode,
            showToday: day != todayKey,
            // Aba do shell: voltar leva à aba Treinos.
            onBack: () => context.go(AppRoutes.athleteTrainings),
            onMonth: (m) {
              if (m != month) goToMonth(m);
            },
            onToday: () => goTo(todayKey),
            onWeekMode: _setWeekMode,
          ),
        ),
        child: RefreshIndicator(
          color: AppColors.brand,
          onRefresh: _refresh,
          child: NexaReadableInset(
            builder: (_, inset) => CustomScrollView(
              key: const Key('training-agenda-scroll'),
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: Column(
                    children: [
                      if (origins.length > 1)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TrainingAgendaFilter(
                            origins: origins,
                            selected: origin,
                            inset: inset,
                            onChanged: (o) => setState(() {
                              _origin = o;
                              _expandedId = null;
                            }),
                          ),
                        ),
                      const SizedBox(height: 6),
                      AgendaSwipe(
                        key: const Key('training-agenda-grid'),
                        onPrevious: turn(-1),
                        onNext: turn(1),
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 16 + inset),
                          child: AgendaFadeIn(
                            key: ValueKey(_gridPage),
                            child: TrainingAgendaGrid(
                              selectedDay: day,
                              todayKey: todayKey,
                              window: window,
                              weekMode: _weekMode,
                              trainings: all,
                              origin: origin,
                              onDay: goTo,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 7),
                      SizedBox(
                        height: 22,
                        child: trainings == null
                            ? null
                            : Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 20 + inset,
                                ),
                                child: TrainingAgendaSummaryLine(
                                  key: const Key('training-agenda-summary'),
                                  summary: trainingAgendaSummary(period),
                                  origin: origin,
                                  weekMode: _weekMode,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _DaySheet(
                    weekMode: _weekMode,
                    onWeekMode: _setWeekMode,
                    onPreviousDay: turnDay(-1),
                    onNextDay: turnDay(1),
                    padding: EdgeInsets.fromLTRB(
                      14 + inset,
                      20,
                      14 + inset,
                      trainingShellBottomPadding(context),
                    ),
                    child: AgendaFadeIn(
                      key: ValueKey('$day ${origin?.name}'),
                      rise: 10,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: _dayContent(
                          day: day,
                          todayKey: todayKey,
                          now: now,
                          all: all,
                          list: list,
                          origin: origin,
                          loading: trainings == null,
                          hasCenter: origins.contains(TrainingOrigin.center),
                          goTo: goTo,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _dayContent({
    required String day,
    required String todayKey,
    required DateTime now,
    required List<TrainingSession> all,
    required List<TrainingSession> list,
    required TrainingOrigin? origin,
    required bool loading,
    required bool hasCenter,
    required ValueChanged<String> goTo,
  }) {
    final ofDay = [
      for (final t in list)
        if (t.dateKey == day) t,
    ];
    final title = _DayTitle(
      title: trainingDayTitle(day, todayKey),
      caption: trainingDayCaption(ofDay.length, day, todayKey),
    );
    if (loading) {
      return [
        title,
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 40),
          child: Center(
            child: CircularProgressIndicator(color: AppColors.brand),
          ),
        ),
      ];
    }
    // O próximo do atleta, não o do filtro: o destaque não troca de treino.
    final next = nextTraining(all, now);
    final hero = ofDay.contains(next) ? next : null;
    final after = nextTrainingAfterDay(list, day, now);
    return [
      title,
      if (ofDay.isEmpty)
        _freeDay(day, todayKey, all, origin, hasCenter: hasCenter),
      if (hero != null)
        TrainingAgendaHero(
          key: Key('training-agenda-row-${hero.id}'),
          training: hero,
          now: now,
          plan: lessonPlanViewFor(
            ref.watch(athleteLessonPlanViewsProvider).valueOrNull ?? const [],
            hero.planKind,
            hero.id,
          ),
        ),
      for (final t in ofDay)
        if (t != hero)
          Padding(
            padding: EdgeInsets.only(
              top: hero == null && t == ofDay.first ? 0 : 8,
            ),
            child: day == todayKey && t.attended
                ? TrainingAgendaDoneCard(
                    key: Key('training-agenda-row-${t.id}'),
                    training: t,
                  )
                : TrainingAgendaCard(
                    key: Key('training-agenda-row-${t.id}'),
                    training: t,
                    now: now,
                    expanded: _expandedId == t.id,
                    onToggle: () => setState(
                      () => _expandedId = _expandedId == t.id ? null : t.id,
                    ),
                  ),
          ),
      if (after != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: TrainingAgendaNextCard(
            key: const Key('training-agenda-next-training'),
            training: after,
            todayKey: todayKey,
            onTap: () => goTo(after.dateKey),
          ),
        ),
    ];
  }

  Widget _freeDay(
    String day,
    String todayKey,
    List<TrainingSession> all,
    TrainingOrigin? origin, {
    required bool hasCenter,
  }) {
    const key = Key('training-agenda-empty');
    final others = all.where((t) => t.dateKey == day).length;
    if (origin != null && others > 0) {
      final what = switch (origin) {
        TrainingOrigin.private => 'particular',
        TrainingOrigin.arena => 'da arena',
        TrainingOrigin.center => 'do centro',
      };
      return TrainingAgendaFreeDay(
        key: key,
        title: 'Sem treino',
        text:
            'Nenhum $what. Há $others '
            '${others == 1 ? 'de outra origem' : 'de outras origens'}.',
        onShowAll: () => setState(() => _origin = null),
      );
    }
    final past = day.compareTo(todayKey) < 0;
    // O servidor manda as aulas do centro com menos antecedência: longe demais,
    // vazio não é livre.
    final uncertain = hasCenter && centerAgendaMayBeMissing(day, todayKey);
    final hasProfessor =
        ref.watch(myProfessorsProvider).valueOrNull?.isNotEmpty ?? false;
    return TrainingAgendaFreeDay(
      key: key,
      title: uncertain ? 'Nada ainda' : 'Dia livre',
      text: past
          ? 'Nenhum treino neste dia.'
          : uncertain
          ? 'As aulas do centro aparecem com até 3 semanas de antecedência.'
          : 'Rede montada e nenhum treino marcado.',
      // Mesma regra do hub: só para quem tem professor.
      onBook: past || !hasProfessor
          ? null
          : () => context.pushNamed(AppRouteNames.athletePrivateLessons),
    );
  }
}

/// Folha do dia: puxador que recolhe o mês, deslize para o dia vizinho.
class _DaySheet extends StatelessWidget {
  const _DaySheet({
    required this.weekMode,
    required this.onWeekMode,
    required this.onPreviousDay,
    required this.onNextDay,
    required this.padding,
    required this.child,
  });

  /// Quanto o alvo do puxador sobe para fora da folha.
  static const _handleLift = 14.0;

  final bool weekMode;
  final ValueChanged<bool> onWeekMode;
  final VoidCallback? onPreviousDay;
  final VoidCallback? onNextDay;
  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Container(
          margin: const EdgeInsets.only(top: _handleLift),
          padding: padding,
          decoration: BoxDecoration(
            color: agendaSheetColor(colors),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            // Só no topo da folha; no claro ela é branca sobre o creme.
            boxShadow: [
              BoxShadow(
                color: ProfessorLinksStyle.line2(colors),
                spreadRadius: 1,
              ),
            ],
          ),
          child: AgendaSwipe(
            key: const Key('training-agenda-sheet'),
            onPrevious: onPreviousDay,
            onNext: onNextDay,
            child: child,
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 44,
          child: Center(
            child: _SheetHandle(weekMode: weekMode, onWeekMode: onWeekMode),
          ),
        ),
      ],
    );
  }
}

/// Puxador da folha: para cima recolhe para a semana, para baixo abre o mês;
/// o toque alterna.
class _SheetHandle extends StatefulWidget {
  const _SheetHandle({required this.weekMode, required this.onWeekMode});

  final bool weekMode;
  final ValueChanged<bool> onWeekMode;

  @override
  State<_SheetHandle> createState() => _SheetHandleState();
}

class _SheetHandleState extends State<_SheetHandle> {
  double _dy = 0;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      excludeFromSemantics: true,
      onVerticalDragStart: (_) => _dy = 0,
      onVerticalDragUpdate: (d) => _dy += d.delta.dy,
      onVerticalDragEnd: (_) {
        if (_dy.abs() > 14) widget.onWeekMode(_dy < 0);
      },
      child: AgendaTap(
        key: const Key('training-agenda-handle'),
        label: widget.weekMode ? 'Abrir o mês' : 'Recolher para a semana',
        onTap: () => widget.onWeekMode(!widget.weekMode),
        child: Container(
          width: 120,
          height: 44,
          alignment: Alignment.topCenter,
          padding: const EdgeInsets.only(top: _DaySheet._handleLift + 7),
          child: Container(
            width: 38,
            height: 5,
            decoration: BoxDecoration(
              color: context.themeColors.onSurface.withValues(alpha: 0.34),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Hoje, quinta 14" e, à direita, "2 TREINOS · EM 2 DIAS".
class _DayTitle extends StatelessWidget {
  const _DayTitle({required this.title, required this.caption});

  final String title;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 10),
      // Com letra grande, a contagem desce para a linha de baixo.
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.end,
        spacing: 8,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              key: const Key('training-agenda-day-title'),
              style: ProfessorLinksStyle.display(23, color: colors.onSurface),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              caption,
              key: const Key('training-agenda-day-caption'),
              style: ProfessorLinksStyle.mono(
                11,
                color: colors.onSurfaceMuted,
              ).copyWith(letterSpacing: 0.4),
            ),
          ),
        ],
      ),
    );
  }
}
