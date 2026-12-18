import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/auth/auth_providers.dart';
import '../../../../../core/router/routes.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../athlete_billing/application/athlete_billing_providers.dart';
import '../../../../athlete_billing/domain/athlete_billing.dart';
import '../../../../athlete_billing/presentation/widgets/athlete_billing_widgets.dart'
    show openAthleteCharge;
import '../../../../athlete_training/application/athlete_training_providers.dart';
import '../../../../athlete_training/domain/athlete_training.dart';
import '../../../../professor_links/application/professor_links_providers.dart';
import '../../../../professor_mode/application/professor_lesson_plans_providers.dart';
import '../../../../professor_mode/domain/professor_lesson_plans.dart';
import '../../../../professor_mode/presentation/lesson_plans/athlete_lesson_plan_pages.dart'
    show openAthleteLessonPlan;
import '../../../../tournaments/domain/tournament_partner_invite.dart';
import '../../../../tournaments/domain/tournament_partner_invite_providers.dart';
import '../../../../tournaments/domain/tournament_registration_navigation.dart';
import '../../../../tournaments/domain/tournament_review_models.dart';
import '../../../../tournaments/domain/tournament_review_providers.dart';
import '../../../domain/athlete_home_pending_items.dart';
import '../../../domain/booking_invite_model.dart';
import '../../../domain/booking_invite_providers.dart';
import 'athlete_home_surface.dart';

/// "Pra resolver": tudo o que espera o atleta (cobrança vencida, convites,
/// avaliação, pagamento de inscrição, feedback do professor) numa faixa que
/// desliza para o lado, do mais urgente ao menos. Some quando não há nada.
class AthleteHomePendingRail extends ConsumerStatefulWidget {
  const AthleteHomePendingRail({super.key});

  @override
  ConsumerState<AthleteHomePendingRail> createState() =>
      _AthleteHomePendingRailState();
}

class _AthleteHomePendingRailState
    extends ConsumerState<AthleteHomePendingRail> {
  // O prazo dos convites ("vence em 3 h") anda sozinho: a faixa se refaz a
  // cada minuto, como fazia o card do convite recebido.
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = buildHomePendingItems(
      overdueCharges: [
        for (final c in ref.watch(athleteOpenChargesProvider) ?? const [])
          if (c.isOverdue) c,
      ],
      bookingInvites:
          ref.watch(pendingBookingInvitesProvider).valueOrNull ?? const [],
      receivedPartnerInvites:
          ref.watch(pendingTournamentPartnerInvitesProvider).valueOrNull ??
              const [],
      pendingReviews:
          ref.watch(pendingTournamentReviewsProvider).valueOrNull ?? const [],
      ongoingPartnerInvites:
          ref.watch(ongoingTournamentPartnerInvitesHomeProvider).valueOrNull ??
              const [],
      currentUid: ref.watch(authProvider).valueOrNull?.uid ?? '',
      centerInvites:
          ref.watch(athleteTrainingCentersDataProvider).valueOrNull?.invites ??
              const [],
      freshFeedback: _freshFeedback(),
      now: DateTime.now(),
    );
    if (items.isEmpty) return const SizedBox.shrink();

    return Padding(
      key: const Key('athlete-home-pending-rail'),
      padding: const EdgeInsets.only(bottom: AppSpacing.sectionGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
            child: AthleteHomeSectionTitle(
              title: 'Pra resolver',
              count: items.length,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: _cardHeight,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding:
                  const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, i) => _PendingCard(
                item: items[i],
                onTap: () => _open(context, items[i]),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Feedback novo do professor: só para quem treina, como na entrada de
  /// Treinos.
  LessonPlanView? _freshFeedback() {
    if (!ref.watch(athleteHasTrainingsProvider)) return null;
    final now = ref.watch(professorLinksClockProvider)();
    final views =
        ref.watch(athleteLessonPlanViewsProvider).valueOrNull ?? const [];
    final feedbacks = trainingFeedbacks(views);
    if (feedbacks.isEmpty) return null;
    return trainingFeedbackIsNew(feedbacks.first, now) ? feedbacks.first : null;
  }

  void _open(BuildContext context, HomePendingItem item) {
    final source = item.source;
    switch (item.kind) {
      case HomePendingKind.overdueCharges:
        final charges = source as List<AthleteCharge>;
        if (charges.length == 1) {
          unawaited(openAthleteCharge(context, charges.first));
        } else {
          context.pushNamed(AppRouteNames.athleteBilling);
        }
      case HomePendingKind.bookingInvite:
        final invite = source as BookingInvite;
        context
            .push(AppRoutes.bookingInvite.replaceAll(':inviteId', invite.id));
      case HomePendingKind.partnerInviteReceived:
        final invite = source as TournamentPartnerInvite;
        context.pushNamed(
          AppRouteNames.tournamentPartnerInvite,
          pathParameters: {'inviteId': invite.id},
        );
      case HomePendingKind.tournamentReview:
        final review = source as TournamentReviewInvite;
        context.pushNamed(
          AppRouteNames.tournamentReview,
          pathParameters: {'tournamentId': review.tournamentId},
        );
      case HomePendingKind.partnerInviteWaiting ||
            HomePendingKind.partnerInvitePayment:
        final invite = source as TournamentPartnerInvite;
        context.pushNamed(
          AppRouteNames.tournamentRegistration,
          pathParameters: {'tournamentId': invite.tournamentId},
          queryParameters: tournamentRegistrationWaitingParams(invite),
        );
      case HomePendingKind.trainingCenterInvite:
        context.pushNamed(AppRouteNames.athleteTrainingAdd);
      case HomePendingKind.trainingFeedback:
        openAthleteLessonPlan(context, (source as LessonPlanView).id);
    }
  }
}

const double _cardHeight = 148;
const double _cardWidth = 200;

class _PendingCard extends StatelessWidget {
  const _PendingCard({required this.item, required this.onTap});

  final HomePendingItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final tone = homePendingToneColor(item.tone);
    final readable = colors.readableTone(tone);
    final overdue = item.tone == HomePendingTone.overdue;
    final background = overdue
        ? Color.alphaBlend(tone.withValues(alpha: 0.10), colors.surfaceRaised)
        : colors.surfaceRaised;

    return SizedBox(
      width: _cardWidth,
      child: Material(
        key: Key('home-pending-${item.id}'),
        color: background,
        borderRadius: BorderRadius.circular(kAthleteHomeCardRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AthleteHomeToneIcon(
                      icon: _iconFor(item.kind),
                      tone: tone,
                    ),
                    const Spacer(),
                    if (item.actionLabel != null)
                      _ActionPill(label: item.actionLabel!, tone: item.tone),
                  ],
                ),
                const Spacer(),
                Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.ui(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  item.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.ui(
                    color: overdue ? readable : colors.onSurfaceMuted,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({required this.label, required this.tone});

  final String label;
  final HomePendingTone tone;

  @override
  Widget build(BuildContext context) {
    // Pagar o atrasado é vermelho; pagar a inscrição é a ação da nexaGO.
    final overdue = tone == HomePendingTone.overdue;
    final background = overdue ? AppColors.live : AppColors.brand;
    final foreground = overdue ? AppColors.white : AppColors.black;
    return Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Text(
        label,
        style: AppTypography.ui(
          color: foreground,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

IconData _iconFor(HomePendingKind kind) => switch (kind) {
      HomePendingKind.overdueCharges => Icons.receipt_long_rounded,
      HomePendingKind.bookingInvite => Icons.calendar_month_rounded,
      HomePendingKind.partnerInviteReceived => Icons.group_rounded,
      HomePendingKind.tournamentReview => Icons.star_rounded,
      HomePendingKind.partnerInviteWaiting => Icons.schedule_rounded,
      HomePendingKind.partnerInvitePayment => Icons.payments_outlined,
      HomePendingKind.trainingCenterInvite => Icons.school_outlined,
      HomePendingKind.trainingFeedback => Icons.chat_bubble_outline_rounded,
    };

/// Cor crua de cada função (o fundo do ícone usa a crua translúcida; o
/// desenho, a versão legível do tema).
Color homePendingToneColor(HomePendingTone tone) => switch (tone) {
      HomePendingTone.overdue => AppColors.live,
      HomePendingTone.pending => AppColors.pending,
      HomePendingTone.invite => AppColors.invite,
      HomePendingTone.good => AppColors.win,
      HomePendingTone.nexago => AppColors.brand,
    };
