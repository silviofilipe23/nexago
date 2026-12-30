import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/nexa_content_width.dart';
import '../../../core/router/navigation_helpers.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/time/nexago_event_timezone.dart';
import '../../athlete/domain/agenda/athlete_agenda_providers.dart';
import '../../athlete/domain/agenda/class_charge_entry.dart';
import '../../athlete_billing/presentation/widgets/athlete_billing_widgets.dart'
    show openTrainingCharges;
import '../../messages/application/messages_providers.dart';
import '../../professor_links/application/professor_links_providers.dart';
import '../../professor_links/presentation/widgets/professor_links_ui.dart';
import '../../professor_mode/application/professor_evaluations_providers.dart';
import '../../professor_mode/application/professor_lesson_plans_providers.dart';
import '../../professor_mode/domain/professor_evaluations.dart';
import '../../professor_mode/domain/professor_lesson_plans.dart';
import '../../professor_mode/presentation/lesson_plans/athlete_lesson_plan_pages.dart'
    show openAthleteLessonPlan;
import '../../professor_mode/presentation/widgets/professor_students_widgets.dart';
import '../application/athlete_training_providers.dart';
import '../domain/athlete_training.dart';
import '../domain/class_presence.dart';
import '../domain/class_review.dart';
import '../domain/training_origin_links.dart';
import '../domain/training_plans.dart';
import 'athlete_training_add_page.dart' show CenterInviteCard;
import 'training_shell_page.dart';
import 'widgets/class_presence_widgets.dart' show openTrainingMakeup;
import 'widgets/training_hub_panel_widgets.dart';
import 'widgets/training_hub_tiles.dart';
import 'widgets/training_origin_widgets.dart' show openTrainingOriginLink;
import 'widgets/training_widgets.dart' show TrainingBadge, openTraining;

/// T2 · Meus treinos — o painel do aluno: seletor de vínculos, próximo
/// treino, números do mês, próximos dias, o que o professor mandou, planos e
/// onde treina.
class AthleteTrainingHubPage extends ConsumerStatefulWidget {
  const AthleteTrainingHubPage({super.key});

  @override
  ConsumerState<AthleteTrainingHubPage> createState() =>
      _AthleteTrainingHubPageState();
}

class _AthleteTrainingHubPageState
    extends ConsumerState<AthleteTrainingHubPage> {
  /// Vínculo escolhido no seletor (`null` = todos).
  (TrainingOrigin, String)? _linkId;

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(professorLinksClockProvider)();
    final todayKey = nexagoEventDayKey(now);
    final trainings = ref.watch(athleteTrainingsProvider);
    final views =
        ref.watch(athleteLessonPlanViewsProvider).valueOrNull ?? const [];
    final evaluations =
        ref.watch(receivedEvaluationsProvider).valueOrNull ?? const [];
    final professors = ref.watch(myProfessorsProvider).valueOrNull;
    final charges = ref.watch(myClassChargesProvider).valueOrNull ?? const [];
    final plans = ref.watch(athleteTrainingPlansProvider).valueOrNull;
    final unread = ref.watch(unreadMessagesCountProvider);
    final pendingReviews =
        ref.watch(pendingClassReviewsProvider) ?? const <PendingReview>[];
    final credits =
        ref.watch(athleteClassCreditsProvider).valueOrNull ?? const [];
    final centers =
        ref.watch(athleteTrainingCentersProvider).valueOrNull ?? const [];
    final invites =
        ref.watch(athleteTrainingCentersDataProvider).valueOrNull?.invites ??
        const [];

    final allUpcoming = trainings == null
        ? const <TrainingSession>[]
        : upcomingTrainings(trainings, now);
    final links = trainingOriginLinks(
      upcoming: allUpcoming,
      plans: plans,
      centers: centers,
      credits: credits,
      todayKey: todayKey,
    );
    // Com um vínculo só não há o que escolher.
    final multi = links.length > 1;
    final link = multi
        ? links.where((l) => (l.origin, l.id) == _linkId).firstOrNull
        : null;
    final upcoming = [
      for (final t in allUpcoming)
        if (link == null || trainingBelongsToLink(t, link, links)) t,
    ];
    final next = upcoming.firstOrNull;
    final stats = trainings == null ? null : trainingMonthStats(trainings, now);
    final streak =
        trainings == null ? 0 : trainingCurrentStreak(trainings, now);
    final showStats =
        link == null && stats != null && (stats.attended > 0 || streak > 0);
    final reviews = [
      for (final r in pendingReviews)
        if (link == null || trainingBelongsToLink(r.training, link, links)) r,
    ];
    final linkCredits = [
      for (final c in credits)
        if (link == null || creditBelongsToLink(c, link)) c,
    ];
    final subtitle = [
      if (links.length > 1)
        '${links.length} VÍNCULOS'
      else if (professors != null && professors.isNotEmpty)
        '${professors.length} ${professors.length == 1 ? 'PROFESSOR' : 'PROFESSORES'}',
      if (upcoming.isNotEmpty)
        // Com os vínculos na frente, o "marcadas" não cabe ao lado dos botões.
        links.length > 1
            ? '${upcoming.length} ${upcoming.length == 1 ? 'AULA' : 'AULAS'}'
            : '${upcoming.length} ${upcoming.length == 1 ? 'AULA MARCADA' : 'AULAS MARCADAS'}',
    ].join(' · ');

    return ProfessorLinksScaffold(
      title: 'Meus treinos',
      subtitle: subtitle.isEmpty ? 'AULAS E PROFESSORES' : subtitle,
      onBack: () => popOrGo(context, AppRoutes.home),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              ProfessorLinksRoundButton(
                key: const Key('training-hub-messages'),
                icon: Icons.chat_bubble_outline_rounded,
                semanticLabel: 'Mensagens',
                onTap: () => context.pushNamed(AppRouteNames.athleteMessages),
              ),
              if (unread > 0)
                Positioned(
                  top: -4,
                  right: -4,
                  child: TrainingBadge(count: unread),
                ),
            ],
          ),
          const SizedBox(width: 8),
          ProfessorLinksRoundButton(
            key: const Key('training-hub-add'),
            icon: Icons.add_rounded,
            semanticLabel: 'Adicionar treino',
            onTap: () => context.pushNamed(AppRouteNames.athleteTrainingAdd),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.brand,
        onRefresh: () async {
          ref.invalidate(myClassAgendaProvider);
          ref.invalidate(myProfessorsProvider);
          ref.invalidate(myClassChargesProvider);
          ref.invalidate(athleteTrainingPlansProvider);
          ref.invalidate(athleteClassCreditsLoadProvider);
          refreshAthleteTrainingCenters(ref);
          await ref.read(myClassAgendaProvider.future);
        },
        child: NexaReadableInset(builder: (_, inset) => ListView(
          padding: EdgeInsets.fromLTRB(
            20 + inset,
            8,
            20 + inset,
            trainingShellBottomPadding(context),
          ),
          children: [
            for (final i in invites) ...[
              CenterInviteCard(
                key: Key('training-hub-invite-${i.studentId}'),
                invite: i,
              ),
              const SizedBox(height: 12),
            ],
            if (multi) ...[
              TrainingLinkSelector(
                key: const Key('training-hub-origin-filter'),
                links: links,
                selected: link,
                onChanged: (l) => setState(
                  () => _linkId = l == null ? null : (l.origin, l.id),
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (trainings == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.brand),
                ),
              )
            else if (next != null)
              TrainingHeroCard(
                key: ValueKey('training-hub-next-${next.id}'),
                training: next,
                todayKey: todayKey,
                plan: lessonPlanViewFor(views, next.planKind, next.id),
                onDetails: () => openTraining(context, next),
              )
            else
              _NoNextTraining(
                canBook: professors != null && professors.isNotEmpty,
              ),
            if (showStats) ...[
              const SizedBox(height: 10),
              TrainingPanelPair(
                TrainingStreakTile(
                  key: const Key('training-stat-streak'),
                  streak: streak,
                ),
                TrainingPresenceTile(
                  key: const Key('training-stat-presence'),
                  percent: stats.presencePercent,
                ),
                stackable: false,
              ),
            ],
            if (reviews.isNotEmpty) ...[
              const SizedBox(height: 10),
              TrainingReviewTile(pending: reviews, todayKey: todayKey),
            ],
            ..._monthAndCredits(
              context,
              attended: showStats ? stats.attended : null,
              credits: linkCredits,
            ),
            if (upcoming.length > 1) ...[
              TrainingPanelTitle(
                'Próximos dias',
                action: 'Agenda completa',
                onAction: () =>
                    context.goNamed(AppRouteNames.athleteTrainingAgenda),
              ),
              TrainingDayCards(
                trainings: upcoming.skip(1).take(3).toList(),
                onOpen: (t) => openTraining(context, t),
              ),
            ],
            if (link == null)
              ..._fromProfessor(context, views, evaluations, now),
            ..._plans(
              context,
              charges: [
                for (final c in charges)
                  if (link == null || chargeBelongsToLink(c, link)) c,
              ],
              plans: plans,
              link: link,
            ),
            if (links.isNotEmpty) ...[
              const TrainingPanelTitle('Onde eu treino'),
              TrainingLinksBlock(
                links: link == null ? links : [link],
                todayKey: todayKey,
                onOpen: (l) => openTrainingOriginLink(context, l),
              ),
            ],
          ],
        )),
      ),
    );
  }

  /// Treinos no mês e crédito de reposição, lado a lado quando há os dois.
  List<Widget> _monthAndCredits(
    BuildContext context, {
    required int? attended,
    required List<ClassMakeupCredit> credits,
  }) {
    final month = attended == null
        ? null
        : TrainingMonthTile(
            key: const Key('training-stat-month'),
            attended: attended,
            wide: credits.isEmpty,
          );
    final credit = credits.isEmpty
        ? null
        : TrainingCreditTile(
            key: const Key('training-hub-credits'),
            credits: credits,
            onTap: () => openTrainingMakeup(
              context,
              creditId: credits.first.creditId,
            ),
          );
    return _pair([?month, ?credit]);
  }

  /// Um bloco na largura toda ou dois lado a lado, com o respiro em cima.
  List<Widget> _pair(List<Widget> tiles) => switch (tiles) {
        [final a, final b] => [
            const SizedBox(height: 10),
            TrainingPanelPair(a, b),
          ],
        [final a] => [const SizedBox(height: 10), a],
        _ => const [],
      };

  /// "Do professor pra você": tarefa, feedback mais recente e avaliação.
  List<Widget> _fromProfessor(
    BuildContext context,
    List<LessonPlanView> views,
    List<ProfessorEvaluation> evaluations,
    DateTime now,
  ) {
    final latest = trainingFeedbacks(views).firstOrNull;
    final homework = latestTrainingHomework(views);
    final evaluation = evaluations.firstOrNull;
    final homeworkTile = homework == null
        ? null
        : TrainingHomeworkTile(
            key: const Key('training-hub-homework'),
            view: homework,
            now: now,
          );
    final received = <Widget>[
      if (latest != null)
        TrainingFeedbackTile(
          key: const Key('training-hub-latest-feedback'),
          view: latest,
          now: now,
          onTap: () => openAthleteLessonPlan(context, latest.id),
        ),
      if (evaluation != null)
        TrainingEvaluationTile(
          key: const Key('training-hub-evaluation'),
          evaluation: evaluation,
          now: now,
          onTap: () => context.pushNamed(
            AppRouteNames.athleteEvaluation,
            pathParameters: {'evaluationId': evaluation.id},
          ),
        ),
    ];
    if (homeworkTile == null && received.isEmpty) return const [];
    return [
      const TrainingPanelTitle('Do professor pra você'),
      if (homeworkTile != null && received.length == 2)
        TrainingPanelPair(
          homeworkTile,
          received.first,
          below: received.last,
        )
      else
        ..._pair([
          ?homeworkTile,
          ...received,
        ]).skip(1),
    ];
  }

  /// "Meus planos": mensalidades em aberto e até dois planos ativos.
  List<Widget> _plans(
    BuildContext context, {
    required List<ClassChargeEntry> charges,
    required MyTrainingPlans? plans,
    required TrainingOriginLink? link,
  }) {
    bool shows(TrainingOrigin origin, String id) =>
        link == null || (link.origin == origin && link.id == id);
    void open() => context.pushNamed(AppRouteNames.athleteTrainingPlans);
    final tiles = <Widget>[
      if (plans != null) ...[
        for (final p in plans.arenaPlans)
          if (shows(TrainingOrigin.arena, p.enrollmentId))
            TrainingPlanTile.arena(
              p,
              key: Key('training-hub-plan-${p.enrollmentId}'),
              onTap: open,
            ),
        for (final p in plans.professorPlans)
          if (shows(TrainingOrigin.private, p.professorUid))
            TrainingPlanTile.professor(
              p,
              key: Key('training-hub-plan-${p.professorUid}'),
              onTap: open,
            ),
      ],
    ].take(2).toList();
    if (charges.isEmpty && tiles.isEmpty) return const [];
    return [
      TrainingPanelTitle(
        'Meus planos',
        action: 'Cobranças',
        onAction: () => openTrainingCharges(context),
      ),
      if (charges.isNotEmpty)
        TrainingChargeTile(
          key: const Key('training-hub-charges'),
          charges: charges,
          onTap: () => openTrainingCharges(context),
        ),
      // Sem mensalidade em cima, os planos colam no título.
      ..._pair(tiles).skip(charges.isEmpty ? 1 : 0),
    ];
  }
}

/// Sem treino marcado: convite para agendar uma particular.
class _NoNextTraining extends StatelessWidget {
  const _NoNextTraining({required this.canBook});

  final bool canBook;

  @override
  Widget build(BuildContext context) {
    return TrainingPanelTile(
      key: const Key('training-hub-empty'),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ProfessorLinksKicker('Próximo treino'),
          const SizedBox(height: 8),
          const ProfessorMutedText(
            'Nenhuma aula marcada por agora. As aulas da sua turma e as '
            'particulares aparecem aqui.',
          ),
          if (canBook) ...[
            const SizedBox(height: 12),
            ProfessorLinksPrimaryButton(
              key: const Key('training-hub-book'),
              label: 'Agendar particular',
              height: 44,
              onPressed: () =>
                  context.pushNamed(AppRouteNames.athletePrivateLessons),
            ),
          ],
        ],
      ),
    );
  }
}
