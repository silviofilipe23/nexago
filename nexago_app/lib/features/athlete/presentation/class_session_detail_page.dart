import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme_colors.dart';
import '../../athlete_training/application/athlete_training_providers.dart';
import '../../athlete_training/domain/athlete_training.dart';
import '../../athlete_training/presentation/widgets/class_presence_widgets.dart';
import '../../athlete_training/presentation/widgets/class_review_widgets.dart';
import '../../professor_links/application/professor_links_providers.dart';
import '../../professor_mode/application/professor_lesson_plans_providers.dart';
import '../../professor_mode/domain/professor_lesson_plans.dart'
    show LessonPlanKind;
import '../../professor_mode/presentation/lesson_plans/athlete_lesson_plan_pages.dart'
    show openAthleteLessonPlan;
import '../domain/agenda/agenda_pass_actions.dart';
import '../domain/agenda/athlete_agenda_logic.dart';
import '../domain/agenda/athlete_agenda_providers.dart';
import '../domain/agenda/class_agenda_entry.dart';
import '../domain/agenda/class_ticket_logic.dart';
import 'class_story_page.dart';
import 'widgets/agenda_pass/agenda_pass_action_runner.dart';
import 'widgets/class_ticket/class_ticket_footer.dart';
import 'widgets/class_ticket/class_ticket_scaffold.dart';
import 'widgets/class_ticket/class_ticket_stub.dart';
import 'widgets/class_ticket/class_ticket_view.dart';

/// Abre o detalhe da aula por cima do shell.
Future<void> openClassSessionDetail(
  BuildContext context,
  ClassAgendaEntry session,
) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ClassSessionDetailPage(session: session),
    ),
  );
}

/// Detalhe da aula do aluno, no desenho "Ingresso": um bilhete com o momento
/// da aula, a presença no canhoto e, no verso, o plano ou o feedback.
///
/// Só junta: o que o bilhete mostra vem de [buildClassTicket], e cada ação é a
/// mesma das telas de Treinos e da Agenda.
class ClassSessionDetailPage extends ConsumerStatefulWidget {
  const ClassSessionDetailPage({super.key, required this.session, this.now});

  final ClassAgendaEntry session;

  /// Relógio injetável para teste.
  final DateTime? now;

  @override
  ConsumerState<ClassSessionDetailPage> createState() =>
      _ClassSessionDetailPageState();
}

class _ClassSessionDetailPageState
    extends ConsumerState<ClassSessionDetailPage> {
  /// De quanto em quanto tempo o bilhete confere a hora ("começa em 36 min",
  /// a abertura do check-in, o fim da aula).
  static const _tick = Duration(seconds: 20);

  late final Timer _timer = Timer.periodic(_tick, (_) => _refreshClock());
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onResume: _refreshClock,
  );

  /// A última versão conhecida da aula: a agenda pode falhar ao recarregar, e
  /// o bilhete não volta para a foto com que a tela abriu.
  late ClassAgendaEntry _entry = widget.session;
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    _timer;
    _lifecycle;
  }

  @override
  void dispose() {
    _timer.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  void _refreshClock() => setState(() {});

  DateTime _now() => widget.now ?? ref.read(professorLinksClockProvider)();

  /// A aula como está agora na agenda; fora da janela dela, a que foi aberta.
  ClassAgendaEntry _watchEntry() {
    final agenda = ref.watch(myClassAgendaProvider).valueOrNull;
    final live = agenda
        ?.where((e) => e.sessionId == widget.session.sessionId)
        .firstOrNull;
    return _entry = live ?? _entry;
  }

  ClassTicket _watchTicket(ClassAgendaEntry entry, DateTime now) =>
      buildClassTicket(
        entry,
        now: now,
        plan: ref.watch(
          athleteLessonPlanViewForProvider((
            kind: LessonPlanKind.session,
            refId: entry.sessionId,
          )),
        ),
        credits: ref.watch(athleteClassCreditsProvider).valueOrNull ?? const [],
        reviews: ref.watch(myClassReviewsProvider).valueOrNull,
      );

  Future<void> _confirm(TrainingSession training) async {
    setState(() => _isSending = true);
    await confirmTrainingPresence(context, ref, training);
    if (mounted) setState(() => _isSending = false);
  }

  ClassTicketStubActions _stubActions(TrainingSession? training) {
    void run(void Function(TrainingSession t) action) {
      if (training != null) action(training);
    }

    return ClassTicketStubActions(
      onGoing: () => run((t) => unawaited(_confirm(t))),
      onNotGoing: () =>
          run((t) => unawaited(showTrainingNotGoingSheet(context, t))),
      onCheckIn: () => run((t) => openTrainingCheckIn(context, t)),
      onMakeup: (creditId) => openTrainingMakeup(context, creditId: creditId),
      isSending: _isSending,
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = _now();
    final entry = _watchEntry();
    final ticket = _watchTicket(entry, now);
    final plan = ticket.back?.view;
    final canNavigate = GoRouter.maybeOf(context) != null;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: context.themeColors.isDark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: ClassTicketScaffold(
        tone: ticket.tone,
        hasBack: plan != null,
        onClose: () => Navigator.of(context).maybePop(),
        ticket: (metrics) => ClassTicketView(
          ticket: ticket,
          metrics: metrics,
          actions: _stubActions(trainingFromClass(entry, now)),
          stats: ticket.showsStory ? watchClassStoryStats(ref, entry) : null,
          onOpenPlan: plan == null || !canNavigate
              ? null
              : () => openAthleteLessonPlan(context, plan.id),
        ),
        footer: _footer(ticket),
      ),
    );
  }

  Widget Function({required bool isCompact})? _footer(ClassTicket ticket) {
    if (ticket.showsShortcuts) return _shortcuts(ticket.entry);
    final reviewKey = ticket.reviewKey;
    if (reviewKey == null && !ticket.showsStory) return null;
    return ({required isCompact}) => ClassTicketAfterwards(
      isCompact: isCompact,
      onReview: reviewKey == null
          ? null
          : (stars) => openClassReview(context, reviewKey, stars: stars),
      onStory: ticket.showsStory
          ? () => unawaited(openClassStory(context, ticket.entry))
          : null,
    );
  }

  /// Os mesmos atalhos do passe da Agenda.
  Widget Function({required bool isCompact})? _shortcuts(
    ClassAgendaEntry entry,
  ) {
    final item = mapClassEntryToAgendaItem(entry);
    if (item == null) return null;
    final hasVenue = agendaItemHasVenue(item);
    final hasDate = agendaItemCalendarUrl(item) != null;
    if (!hasVenue && !hasDate) return null;
    void run(AgendaPassActionKind kind) =>
        unawaited(runAgendaPassAction(context, ref, item, kind));
    return ({required isCompact}) => ClassTicketShortcuts(
      isCompact: isCompact,
      onDirections: hasVenue
          ? () => run(AgendaPassActionKind.directions)
          : null,
      onCalendar: hasDate
          ? () => run(AgendaPassActionKind.addToCalendar)
          : null,
    );
  }
}
