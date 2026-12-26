import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/nexa_content_width.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/time/nexago_event_timezone.dart';
import '../../athlete/domain/agenda/athlete_agenda_providers.dart';
import '../../athlete/domain/agenda/class_charge_entry.dart';
import '../../athlete_billing/presentation/widgets/athlete_billing_widgets.dart'
    show openTrainingCharges;
import '../../messages/application/messages_providers.dart';
import '../../messages/domain/messages.dart';
import '../../messages/presentation/messages_widgets.dart'
    show openConversationWith;
import '../../professor_links/application/professor_links_providers.dart';
import '../../professor_links/presentation/widgets/professor_links_ui.dart';
import '../../professor_mode/presentation/availability/athlete_private_lessons_pages.dart'
    show openPrivateLessonBooking;
import '../../professor_mode/presentation/availability/reschedule_widgets.dart'
    show requestLessonRescheduleFlow;
import '../application/athlete_training_providers.dart';
import '../domain/athlete_training.dart';
import '../domain/class_presence.dart';
import '../domain/class_review.dart';
import '../domain/training_center.dart';
import '../domain/training_plans.dart';
import 'athlete_training_plans_page.dart' show openClassInvoice;
import 'training_shell_page.dart';
import 'widgets/class_presence_widgets.dart';
import 'widgets/class_review_widgets.dart' show openClassReview;
import 'widgets/training_hub_panel_widgets.dart';
import 'widgets/training_more_tiles.dart';
import 'widgets/training_origin_widgets.dart' show openCenterInvoice;
import 'widgets/training_shortcuts.dart';
import 'widgets/training_widgets.dart' show openTraining;

/// O que a grade destaca: treino para avaliar, mensalidade em aberto ou nada
/// pendente.
enum _Arrangement { reviews, charges, clear }

/// Aba "Mais" de Meus treinos: um bloco por destino que não virou aba, cada um
/// já com o dado. Segurar um bloco abre os atalhos dele.
class AthleteTrainingMorePage extends ConsumerStatefulWidget {
  const AthleteTrainingMorePage({super.key});

  @override
  ConsumerState<AthleteTrainingMorePage> createState() =>
      _AthleteTrainingMorePageState();
}

class _AthleteTrainingMorePageState
    extends ConsumerState<AthleteTrainingMorePage> {
  /// Conversa sendo aberta: o servidor cria ou acha antes de navegar.
  bool _opening = false;

  Future<void> _message(String professorUid) async {
    if (_opening) return;
    setState(() => _opening = true);
    await openConversationWith(
      context,
      () => ref
          .read(messagesRepositoryProvider)
          .openStudentConversation(professorUid),
      professorMode: false,
    );
    if (mounted) setState(() => _opening = false);
  }

  void _push(String name) => context.pushNamed(name);

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(professorLinksClockProvider)();
    final todayKey = nexagoEventDayKey(now);
    final trainings = ref.watch(athleteTrainingsProvider);
    final myReviews = ref.watch(myClassReviewsProvider);
    final pending =
        ref.watch(pendingClassReviewsProvider) ?? const <PendingReview>[];
    final professorsAsync = ref.watch(myProfessorsProvider);
    final professors = professorsAsync.valueOrNull;
    final chargesAsync = ref.watch(myClassChargesProvider);
    final plansAsync = ref.watch(athleteTrainingPlansProvider);
    final plans = plansAsync.valueOrNull;
    final centersAsync = ref.watch(athleteTrainingCentersProvider);
    final centers = centersAsync.valueOrNull ?? const <TrainingCenterLink>[];
    final credits =
        ref.watch(athleteClassCreditsProvider).valueOrNull ??
        const <ClassMakeupCredit>[];

    final upcoming = trainings == null
        ? const <TrainingSession>[]
        : upcomingTrainings(trainings, now);
    final next = upcoming.firstOrNull;
    final nextPrivate = upcoming.where((t) => t.isPrivate).firstOrNull;
    final charges = _openCharges(
      chargesAsync.valueOrNull ?? const [],
      centers,
      todayKey,
    );
    final hasPlans =
        !(plans?.isEmpty ?? true) ||
        centers.any((c) => c.enrollments.isNotEmpty || c.invoices.isNotEmpty);
    final known = professors ?? const <MyProfessor>[];

    final arrangement = pending.isNotEmpty
        ? _Arrangement.reviews
        : charges.isNotEmpty
        ? _Arrangement.charges
        : _Arrangement.clear;
    final roomy = arrangement != _Arrangement.reviews;
    final clear = arrangement == _Arrangement.clear;

    final classShortcuts = _classShortcuts(next, credits, now);
    final reviewShortcuts = _reviewShortcuts(pending);
    final planShortcuts = _planShortcuts(charges, plans, centers);
    final professorShortcuts = _professorShortcuts(known);
    final privateShortcuts = _privateShortcuts(nextPrivate, known, now);
    final hasMenu = [
      classShortcuts,
      reviewShortcuts,
      planShortcuts,
      professorShortcuts,
      privateShortcuts,
    ].any(trainingHasShortcuts);
    final loadingPlans =
        _loading(chargesAsync) ||
        _loading(plansAsync) ||
        _loading(centersAsync);
    // "Tudo em dia" só com as respostas na mão e de quem já treina por aqui.
    final settled =
        clear &&
        trainings != null &&
        !loadingPlans &&
        !_loading(myReviews) &&
        (trainings.isNotEmpty || hasPlans);

    final classes = TrainingMoreClassesTile(
      key: const Key('training-more-classes'),
      loading: trainings == null,
      next: next,
      stats: trainings == null ? null : trainingMonthStats(trainings, now),
      todayKey: todayKey,
      roomy: roomy,
      shortcuts: classShortcuts,
      onTap: () => _push(AppRouteNames.athleteTrainingClasses),
      onAdd: known.isNotEmpty
          ? (
              label: 'Agendar particular',
              onTap: () => _push(AppRouteNames.athletePrivateLessons),
            )
          : (
              label: 'Adicionar treino',
              onTap: () => _push(AppRouteNames.athleteTrainingAdd),
            ),
    );
    void openReviews() => _push(AppRouteNames.athleteTrainingReviews);
    final reviews = pending.isNotEmpty
        ? TrainingMorePendingReviewTile(
            key: const Key('training-more-reviews'),
            pending: pending,
            shortcuts: reviewShortcuts,
            onTap: openReviews,
          )
        : TrainingMoreReviewsTile(
            key: const Key('training-more-reviews'),
            loading:
                (trainings == null || _loading(myReviews)) &&
                !myReviews.hasError,
            hasReviews: myReviews.valueOrNull?.isNotEmpty ?? false,
            wide: !clear,
            onTap: openReviews,
          );
    final plansTile = TrainingMorePlansTile(
      key: const Key('training-more-plans'),
      loading: loadingPlans,
      charges: charges,
      hasPlans: hasPlans,
      shortcuts: planShortcuts,
      onTap: () => _push(AppRouteNames.athleteTrainingPlans),
    );
    final professorsTile = TrainingMoreProfessorsTile(
      key: const Key('training-more-professors'),
      professors: professors,
      failed: professorsAsync.hasError,
      opening: _opening,
      roomy: clear,
      shortcuts: professorShortcuts,
      onTap: () => _push(AppRouteNames.athleteTrainingProfessors),
    );
    final privateTile = TrainingMorePrivateTile(
      key: const Key('training-more-private'),
      loading: trainings == null,
      next: nextPrivate,
      canBook: known.isNotEmpty,
      wide: clear,
      shortcuts: privateShortcuts,
      onTap: () => _push(AppRouteNames.athletePrivateLessons),
    );
    final find = TrainingMoreFindTile(
      key: const Key('training-more-find'),
      roomy: clear,
      onTap: () => _push(AppRouteNames.athleteTrainingFindProfessor),
    );
    final pairs = TrainingPanelPair(
      plansTile,
      professorsTile,
      belowLeft: find,
      below: privateTile,
    );

    return ProfessorLinksScaffold(
      title: 'Mais',
      subtitle: settled
          ? 'Tudo em dia'
          : hasMenu
          ? 'Segure um bloco para ver atalhos'
          : 'Aulas, professores e pagamentos',
      subtitleStyle: AppTypography.soraRegular(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: trainingPanelMuted(context.themeColors),
      ),
      // Aba do shell: voltar leva à aba Treinos.
      onBack: () => context.go(AppRoutes.athleteTrainings),
      body: RefreshIndicator(
        color: AppColors.brand,
        onRefresh: () async {
          ref.invalidate(myClassAgendaProvider);
          ref.invalidate(myProfessorsProvider);
          ref.invalidate(myClassChargesProvider);
          ref.invalidate(athleteTrainingPlansProvider);
          ref.invalidate(athleteClassCreditsProvider);
          refreshAthleteTrainingCenters(ref);
          await ref.read(myClassAgendaProvider.future);
        },
        child: NexaReadableInset(
          builder: (context, inset) => ListView(
            padding: EdgeInsets.fromLTRB(
              20 + inset,
              8,
              20 + inset,
              trainingShellBottomPadding(context),
            ),
            children: [
              AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : AppMotion.slow,
                switchInCurve: AppMotion.curve,
                switchOutCurve: AppMotion.curve,
                layoutBuilder: _gridLayout,
                child: Column(
                  key: ValueKey(arrangement),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, block) in switch (arrangement) {
                      _Arrangement.reviews => [classes, reviews, pairs],
                      _Arrangement.charges => [classes, pairs, reviews],
                      _Arrangement.clear => [
                        classes,
                        privateTile,
                        TrainingPanelPair(professorsTile, find),
                        TrainingPanelPair(reviews, plansTile),
                      ],
                    }.indexed) ...[
                      if (i > 0) const SizedBox(height: 10),
                      block,
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// O arranjo que sai fica no lugar enquanto some, sem receber toque.
  static Widget _gridLayout(Widget? current, List<Widget> previous) => Stack(
    alignment: Alignment.topCenter,
    children: [
      for (final p in previous)
        IgnorePointer(
          key: p.key,
          child: ExcludeSemantics(child: p),
        ),
      ?current,
    ],
  );

  static bool _loading(AsyncValue<Object?> v) => !v.hasValue && !v.hasError;

  /// Arena e professor (`getMyClassCharges`) e as faturas do centro, como em
  /// Planos e pagamentos; a que vence primeiro na frente.
  List<TrainingOpenCharge> _openCharges(
    List<ClassChargeEntry> classCharges,
    List<TrainingCenterLink> centers,
    String todayKey,
  ) {
    String order(TrainingOpenCharge c) =>
        c.dueDate.isEmpty ? '9999' : c.dueDate;
    return [
      for (final c in classCharges)
        TrainingOpenCharge(
          payee: c.arenaName,
          reais: c.amountReais,
          dueDate: c.dueDate,
          overdue: c.overdue,
          pay: c.canPayOnline
              ? () => openClassInvoice(context, c.invoiceUrl!)
              : null,
        ),
      for (final c in centers)
        for (final i in c.openInvoices)
          TrainingOpenCharge(
            payee: c.name,
            reais: i.amountReais,
            dueDate: i.dueDate,
            overdue: i.isOverdue(todayKey),
            pay: () => openCenterInvoice(context, c.centerId, i.invoiceId),
          ),
    ]..sort((a, b) => order(a).compareTo(order(b)));
  }

  // ── atalhos ─────────────────────────────────────────────────────────────

  List<TrainingShortcut> _classShortcuts(
    TrainingSession? next,
    List<ClassMakeupCredit> credits,
    DateTime now,
  ) {
    final presence = next == null ? null : trainingPresenceStatus(next, now);
    return [
      if (next != null)
        TrainingShortcut(
          id: 'class-next',
          label: 'Ver aula de ${trainingShortDate(next.dateKey)}',
          icon: Icons.event_outlined,
          onTap: () => openTraining(context, next),
        ),
      if (presence == TrainingPresenceStatus.checkIn)
        TrainingShortcut(
          id: 'class-checkin',
          label: 'Fazer check-in',
          icon: Icons.location_on_outlined,
          onTap: () => openTrainingCheckIn(context, next!),
        ),
      if (presence == TrainingPresenceStatus.awaiting ||
          presence == TrainingPresenceStatus.notGoing)
        TrainingShortcut(
          id: 'class-confirm',
          label: 'Confirmar presença',
          icon: Icons.check_rounded,
          onTap: () => confirmTrainingPresence(context, ref, next!),
        ),
      if (presence == TrainingPresenceStatus.awaiting ||
          presence == TrainingPresenceStatus.going)
        TrainingShortcut(
          id: 'class-not-going',
          label: 'Avisar que não vou',
          icon: Icons.event_busy_outlined,
          onTap: () => showTrainingNotGoingSheet(context, next!),
        ),
      if (credits.isNotEmpty)
        TrainingShortcut(
          id: 'class-makeup',
          label: credits.length == 1
              ? 'Repor aula (1 crédito)'
              : 'Repor aula (${credits.length} créditos)',
          icon: Icons.replay_rounded,
          onTap: () =>
              openTrainingMakeup(context, creditId: credits.first.creditId),
        ),
      TrainingShortcut(
        id: 'class-agenda',
        label: 'Agenda completa',
        icon: Icons.calendar_month_outlined,
        onTap: () => context.goNamed(AppRouteNames.athleteTrainingAgenda),
      ),
    ];
  }

  List<TrainingShortcut> _reviewShortcuts(List<PendingReview> pending) => [
    if (pending.isNotEmpty) ...[
      TrainingShortcut(
        id: 'review-start',
        label:
            'Avaliar treino de '
            '${trainingShortDate(pending.first.training.dateKey)}',
        icon: Icons.star_outline_rounded,
        onTap: () => openClassReview(context, pending.first.key),
      ),
      TrainingShortcut(
        id: 'review-list',
        label: 'Ver notas que você deu',
        icon: Icons.format_list_bulleted_rounded,
        onTap: () => _push(AppRouteNames.athleteTrainingReviews),
      ),
    ],
  ];

  List<TrainingShortcut> _planShortcuts(
    List<TrainingOpenCharge> charges,
    MyTrainingPlans? plans,
    List<TrainingCenterLink> centers,
  ) {
    final payable = charges.where((c) => c.pay != null).firstOrNull;
    return [
      if (payable != null)
        TrainingShortcut(
          id: 'plan-pay',
          label: charges.length == 1
              ? 'Pagar mensalidade'
              : 'Pagar ${payable.payee}',
          icon: Icons.payments_outlined,
          onTap: payable.pay!,
        ),
      if (charges.isNotEmpty || !(plans?.isEmpty ?? true))
        TrainingShortcut(
          id: 'plan-charges',
          label: 'Ver cobranças',
          icon: Icons.receipt_long_outlined,
          onTap: () => openTrainingCharges(context),
        ),
      // Os dois primeiros planos; o resto está em Planos e pagamentos.
      ...[
        for (final p in plans?.arenaPlans ?? const <ArenaTrainingPlan>[])
          TrainingShortcut(
            id: 'plan-${p.enrollmentId}',
            label: 'Plano em ${p.arenaName}',
            icon: Icons.credit_card_outlined,
            onTap: () => context.pushNamed(
              AppRouteNames.athleteTrainingArenaClass,
              pathParameters: {'enrollmentId': p.enrollmentId},
            ),
          ),
        for (final p
            in plans?.professorPlans ?? const <ProfessorTrainingPlan>[])
          TrainingShortcut(
            id: 'plan-${p.professorUid}',
            label: 'Plano com ${trainingFirstName(p.professorName)}',
            icon: Icons.credit_card_outlined,
            onTap: () => context.pushNamed(
              AppRouteNames.athleteTrainingPrivateLink,
              pathParameters: {'professorUid': p.professorUid},
            ),
          ),
        for (final c in centers)
          if (c.enrollments.isNotEmpty)
            TrainingShortcut(
              id: 'plan-${c.centerId}',
              label: 'Plano em ${c.name}',
              icon: Icons.credit_card_outlined,
              onTap: () => context.pushNamed(
                AppRouteNames.athleteTrainingCenter,
                pathParameters: {'centerId': c.centerId},
                queryParameters: const {'aba': 'plano'},
              ),
            ),
      ].take(2),
    ];
  }

  List<TrainingShortcut> _professorShortcuts(List<MyProfessor> professors) => [
    for (final p in professors.take(2))
      _messageShortcut(p.professorUid, p.name),
    ..._bookShortcuts(professors),
  ];

  List<TrainingShortcut> _privateShortcuts(
    TrainingSession? next,
    List<MyProfessor> professors,
    DateTime now,
  ) {
    final lesson = next?.privateLesson;
    return [
      ..._bookShortcuts(professors),
      if (lesson != null && lesson.canRescheduleAt(now))
        TrainingShortcut(
          id: 'private-reschedule',
          label: 'Remarcar ${trainingShortDate(next!.dateKey)}',
          icon: Icons.schedule_rounded,
          onTap: () => requestLessonRescheduleFlow(
            context,
            ref,
            lessonId: lesson.id,
            professorUid: lesson.professorUid,
            currentStartAt: lesson.startAt,
            successMessage: 'Pedido enviado ao professor',
          ),
        ),
      if (lesson != null && lesson.professorUid.isNotEmpty)
        _messageShortcut(lesson.professorUid, lesson.professorName),
    ];
  }

  TrainingShortcut _messageShortcut(String uid, String name) =>
      TrainingShortcut(
        id: 'message-$uid',
        label: 'Mensagem para ${trainingFirstName(name)}',
        icon: Icons.chat_bubble_outline_rounded,
        onTap: () => _message(uid),
      );

  List<TrainingShortcut> _bookShortcuts(List<MyProfessor> professors) => [
    for (final p in professors.take(2))
      TrainingShortcut(
        id: 'book-${p.professorUid}',
        label: professors.length == 1
            ? 'Agendar aula'
            : 'Agendar com ${trainingFirstName(p.name)}',
        icon: Icons.calendar_today_outlined,
        onTap: () => openPrivateLessonBooking(
          context,
          professorUid: p.professorUid,
          professorName: p.name,
        ),
      ),
  ];
}
