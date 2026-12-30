import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/errors/friendly_error_message.dart';
import '../../../../../core/links/open_external_url.dart';
import '../../../../../core/router/routes.dart';
import '../../../../../core/ui/app_snackbar.dart';
import '../../../../arenas/domain/booking_story.dart';
import '../../../../arenas/domain/my_booking_item.dart';
import '../../../../arenas/presentation/arena_booking_navigation.dart';
import '../../../../arenas/presentation/booking_story_page.dart';
import '../../../../athlete_billing/presentation/widgets/athlete_billing_widgets.dart'
    show openAthleteCharge;
import '../../../../athlete_training/presentation/widgets/class_presence_widgets.dart';
import '../../../../home_banners/application/home_banners_providers.dart';
import '../../../../home_banners/domain/home_banner.dart';
import '../../../../home_banners/presentation/home_banner_navigation.dart';
import '../../../../professor_mode/domain/professor_lesson_plans.dart';
import '../../../../professor_mode/presentation/lesson_plans/athlete_lesson_plan_pages.dart'
    show openAthleteLessonPlan;
import '../../../../tournaments/domain/registration_progress_logic.dart';
import '../../../../tournaments/domain/tournament_partner_invite.dart';
import '../../../../tournaments/domain/tournament_registration_navigation.dart';
import '../../../../tournaments/domain/tournament_review_models.dart';
import '../../../domain/athlete_shell_providers.dart';
import '../../../domain/booking_invite_model.dart';
import '../../../domain/booking_played_today.dart';
import '../../../domain/home_pile/home_pile_actions.dart';
import '../../../domain/home_pile/home_pile_card.dart';
import '../../../domain/home_pile/home_pile_session.dart';
import '../../booking_details_page.dart';
import '../booking_details/booking_details_team_providers.dart';
import '../booking_details/booking_invite_sheet.dart';
import 'home_pile_body_registration_cancel.dart';

/// Executa a ação [kind] de [card]: a mesma rota ou serviço que a Início já
/// usava. Ação que não é do tipo do cartão não faz nada.
///
/// [onWaiting] avisa que a resposta agora depende do servidor: é a hora de
/// mostrar espera (no cancelamento, só depois do "sim" no diálogo). O futuro
/// termina quando a ação acabou; o que só abre tela termina na hora.
Future<void> runHomePileAction(
  BuildContext context,
  WidgetRef ref,
  HomePileCard card,
  HomePileActionKind kind, {
  VoidCallback? onWaiting,
}) async {
  final session = ref.read(homePileSessionProvider.notifier);
  switch (kind) {
    case HomePileActionKind.later:
      session.defer(card);
      return;
    case HomePileActionKind.acknowledge:
      session.acknowledge(card);
      return;
    case HomePileActionKind.openTrainings:
      unawaited(context.pushNamed(AppRouteNames.athleteTrainings));
      return;
    case HomePileActionKind.openCharges:
      unawaited(context.pushNamed(AppRouteNames.athleteBilling));
      return;
    case HomePileActionKind.reserveCourt:
      openCourtBookingTab(ref.read);
      return;
    case HomePileActionKind.findPartner:
      unawaited(context.pushNamed(AppRouteNames.friendlyMatchHub));
      return;
    case HomePileActionKind.browseTournaments:
      unawaited(context.pushNamed(AppRouteNames.tournamentDiscoveryList));
      return;
    default:
      break;
  }
  switch (card) {
    case HomePileFocusCard(:final focus):
      if (kind != HomePileActionKind.openFocus) return;
      _pushTournament(
        context,
        AppRouteNames.tournamentFocus,
        focus.tournamentId,
      );
    case HomePileBookingCard():
      await _runBooking(context, ref, card, kind);
    case HomePileTrainingCard():
      await _runTraining(context, ref, card, kind, onWaiting);
    case HomePilePendingCard():
      await _runPending(context, card, kind);
    case HomePileRegistrationCard(:final progress):
      await _runRegistration(context, progress, kind, onWaiting);
    case HomePileFirstTournamentCard(:final tournament):
      if (kind != HomePileActionKind.openTournament || tournament == null) {
        return;
      }
      _pushTournament(context, AppRouteNames.tournamentDetail, tournament.id);
    case HomePileNewsCard(:final banner):
      _runNews(context, ref, banner, kind);
    case HomePileFirstReserveCard():
      break;
  }
}

void _pushTournament(
  BuildContext context,
  String route,
  String tournamentId, {
  Map<String, String> query = const {},
}) => unawaited(
  context.pushNamed(
    route,
    pathParameters: {'tournamentId': tournamentId},
    queryParameters: query,
  ),
);

// ── Reserva ──────────────────────────────────────────────────────────────

Future<void> _runBooking(
  BuildContext context,
  WidgetRef ref,
  HomePileBookingCard card,
  HomePileActionKind kind,
) async {
  final booking = card.booking;
  switch (kind) {
    // Pagar e fazer check-in acontecem nos detalhes (o check-in confere a
    // localização lá).
    case HomePileActionKind.payBooking ||
        HomePileActionKind.bookingCheckIn ||
        HomePileActionKind.bookingDetails:
      _openBookingDetails(context, ref, booking);
    case HomePileActionKind.directions:
      await _openDirections(context, booking.arenaName);
    case HomePileActionKind.inviteToBooking:
      await _inviteToBooking(context, ref, card);
    case HomePileActionKind.postBookingStory:
      unawaited(
        openBookingStory(context, BookingStoryArgs.fromBooking(booking)),
      );
    default:
      break;
  }
}

void _openBookingDetails(
  BuildContext context,
  WidgetRef ref,
  MyBookingItem booking,
) {
  final start = parseBookingStartAt(booking);
  if (start == null) {
    openDiscoverAgendaTab(context, ref: ref);
    return;
  }
  unawaited(
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BookingDetailsPage(
          bookingId: booking.id,
          arenaId: booking.arenaId,
          arenaName: booking.arenaName,
          courtName: booking.courtName ?? '',
          startAt: start,
          endAt:
              parseBookingEndAt(booking) ?? start.add(const Duration(hours: 1)),
          status: booking.rawStatus,
          confirmedParticipants: booking.confirmedParticipants,
          amountReais: booking.amountReais,
          paymentType: booking.paymentType,
        ),
      ),
    ),
  );
}

Future<void> _openDirections(BuildContext context, String arenaName) async {
  final query = Uri.encodeComponent(arenaName);
  final opened = await openExternalUrl(
    'https://www.google.com/maps/search/?api=1&query=$query',
  );
  if (!opened && context.mounted) {
    showAppSnackBar(context, 'Não foi possível abrir o mapa.', isError: true);
  }
}

Future<void> _inviteToBooking(
  BuildContext context,
  WidgetRef ref,
  HomePileBookingCard card,
) async {
  final booking = card.booking;
  final team = ref.read(bookingDetailsTeamProvider(booking.id)).valueOrNull;
  if (team == null || !team.viewerIsOwner || team.openSlots == 0) return;
  await showBookingInviteSheet(
    context,
    bookingId: booking.id,
    arenaName: booking.arenaName,
    startAt: card.startsAt,
    openSlots: team.openSlots,
    playingUids: {?team.ownerUid, ...team.participantUids},
  );
}

// ── Treino ───────────────────────────────────────────────────────────────

Future<void> _runTraining(
  BuildContext context,
  WidgetRef ref,
  HomePileTrainingCard card,
  HomePileActionKind kind,
  VoidCallback? onWaiting,
) async {
  switch (kind) {
    case HomePileActionKind.trainingGoing:
      await _confirmPresence(context, ref, card, onWaiting);
    case HomePileActionKind.trainingNotGoing:
      await showTrainingNotGoingSheet(context, card.training);
    case HomePileActionKind.trainingCheckIn:
      openTrainingCheckIn(context, card.training);
    case HomePileActionKind.openLessonPlan:
      final plan = card.plan;
      if (plan != null) openAthleteLessonPlan(context, plan.id);
    default:
      break;
  }
}

Future<void> _confirmPresence(
  BuildContext context,
  WidgetRef ref,
  HomePileTrainingCard card,
  VoidCallback? onWaiting,
) async {
  // O cartão pode sair da tela durante a espera; a sessão continua valendo.
  final session = ref.read(homePileSessionProvider.notifier);
  onWaiting?.call();
  try {
    // Já avisa o sucesso e a recusa do servidor.
    final confirmed = await confirmTrainingPresence(
      context,
      ref,
      card.training,
    );
    if (confirmed) session.acknowledge(card);
  } on Object catch (error) {
    if (!context.mounted) return;
    _showFailure(context, error, 'Não foi possível confirmar sua presença');
  }
}

// ── Pra resolver ─────────────────────────────────────────────────────────

Future<void> _runPending(
  BuildContext context,
  HomePilePendingCard card,
  HomePileActionKind kind,
) async {
  switch ((kind, card.item.source)) {
    case (HomePileActionKind.payCharge, _) when card.charges.isNotEmpty:
      await openAthleteCharge(context, card.charges.first);
    case (HomePileActionKind.openBookingInvite, final BookingInvite invite):
      unawaited(
        context.push(
          AppRoutes.bookingInvite.replaceAll(':inviteId', invite.id),
        ),
      );
    case (
      HomePileActionKind.openPartnerInvite,
      final TournamentPartnerInvite invite,
    ):
      unawaited(
        context.pushNamed(
          AppRouteNames.tournamentPartnerInvite,
          pathParameters: {'inviteId': invite.id},
        ),
      );
    case (
      HomePileActionKind.reviewTournament,
      final TournamentReviewInvite review,
    ):
      _pushTournament(
        context,
        AppRouteNames.tournamentReview,
        review.tournamentId,
      );
    case (
      HomePileActionKind.openInviteRegistration,
      final TournamentPartnerInvite invite,
    ):
      _pushTournament(
        context,
        AppRouteNames.tournamentRegistration,
        invite.tournamentId,
        query: {
          ...tournamentRegistrationWaitingParams(invite),
          ...registrationFromHomeParams,
        },
      );
    case (HomePileActionKind.openCenterInvite, _):
      unawaited(context.pushNamed(AppRouteNames.athleteTrainingAdd));
    case (HomePileActionKind.openFeedback, final LessonPlanView view):
      openAthleteLessonPlan(context, view.id);
    default:
      break;
  }
}

// ── Inscrição em andamento ───────────────────────────────────────────────

Future<void> _runRegistration(
  BuildContext context,
  RegistrationProgress progress,
  HomePileActionKind kind,
  VoidCallback? onWaiting,
) async {
  switch (kind) {
    case HomePileActionKind.continueRegistration:
      _pushTournament(
        context,
        AppRouteNames.tournamentRegistration,
        progress.tournamentId,
        query: {
          ...registrationProgressResumeParams(progress),
          ...registrationFromHomeParams,
        },
      );
    case HomePileActionKind.cancelRegistration:
      await cancelHomePileRegistration(context, progress, onWaiting: onWaiting);
    default:
      break;
  }
}

// ── Novidade ─────────────────────────────────────────────────────────────

void _runNews(
  BuildContext context,
  WidgetRef ref,
  HomeBanner banner,
  HomePileActionKind kind,
) {
  final tracker = ref.read(homeBannerTrackerProvider);
  switch (kind) {
    case HomePileActionKind.openNews:
      tracker.mark(banner, HomeBannerMark.clicked);
      unawaited(openHomeBannerDestination(context, ref, banner));
    case HomePileActionKind.dismissNews:
      tracker
        ..mark(banner, HomeBannerMark.dismissed)
        ..hide(banner);
    default:
      break;
  }
}

void _showFailure(BuildContext context, Object error, String action) =>
    showAppSnackBar(
      context,
      friendlyErrorMessage(
        error,
        action: action,
        logReason: 'home_pile_action',
      ),
      isError: true,
    );
