import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/features/arenas/domain/my_booking_item.dart';
import 'package:nexago_app/features/arenas/domain/my_bookings_providers.dart';
import 'package:nexago_app/features/athlete/domain/athlete_home_registration_progress_providers.dart';
import 'package:nexago_app/features/athlete/domain/booking_invite_providers.dart';
import 'package:nexago_app/features/athlete/domain/home_pile/home_pile_providers.dart';
import 'package:nexago_app/features/athlete_billing/application/athlete_billing_providers.dart';
import 'package:nexago_app/features/athlete_billing/domain/athlete_billing.dart';
import 'package:nexago_app/features/athlete_training/application/athlete_training_providers.dart';
import 'package:nexago_app/features/athlete_training/domain/athlete_training.dart';
import 'package:nexago_app/features/athlete_training/domain/training_center.dart';
import 'package:nexago_app/features/home_banners/application/home_banners_providers.dart';
import 'package:nexago_app/features/home_banners/domain/home_banner.dart';
import 'package:nexago_app/features/home_banners/domain/home_banner_logic.dart';
import 'package:nexago_app/features/professor_mode/application/professor_lesson_plans_providers.dart';
import 'package:nexago_app/features/tournaments/data/my_tournament_registrations_repository.dart';
import 'package:nexago_app/features/tournaments/domain/athlete_tournament_day_logic.dart';
import 'package:nexago_app/features/tournaments/domain/athlete_tournament_day_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_review_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_review_providers.dart';

import 'package:nexago_app/features/tournaments/domain/registration_progress_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite.dart';

import 'home_pile_test_support.dart';

/// As fontes da pilha, todas respondidas e vazias; cada teste troca o que quer.
class PileSources {
  PileSources({
    Stream<List<MyBookingItem>>? bookings,
    this.openBookings,
    this.openReviews,
    this.charges = const [],
    this.trainings = const [],
    this.partnerInvites = const [],
    this.registrations = const [],
    this.eventRegistrations = const [],
    this.focus,
    this.cards,
    this.bannerReads,
    DateTime Function()? clock,
    Stream<User?>? auth,
  }) : bookings = bookings ?? Stream.value(const []),
       clock = clock ?? (() => pileNow),
       auth = auth ?? Stream.value(MockUser(uid: 'u1'));

  final Stream<List<MyBookingItem>> bookings;

  /// Abrem a fonte a cada leitura, para contar e mudar a resposta.
  final Stream<List<MyBookingItem>> Function()? openBookings;
  final Stream<List<TournamentReviewInvite>> Function()? openReviews;
  final List<AthleteCharge>? charges;
  final List<TrainingSession>? trainings;
  final List<TournamentPartnerInvite> partnerInvites;
  final List<RegistrationProgress> registrations;

  /// Inscrições do dia de torneio: dizem qual lado da partida é o do atleta.
  final List<MyTournamentRegistration> eventRegistrations;
  final AthleteNextMatch? focus;
  final Stream<List<TournamentMatchCardViewModel>>? cards;
  final void Function()? bannerReads;
  final DateTime Function() clock;
  final Stream<User?> auth;

  List<Override> get overrides => [
    authProvider.overrideWith((ref) => auth),
    homePileClockProvider.overrideWithValue(clock),
    myBookingsStreamProvider.overrideWith(
      (ref) => openBookings?.call() ?? bookings,
    ),
    myTournamentRegistrationsProvider.overrideWith(
      (ref) => Stream.value(const []),
    ),
    athleteHomeInProgressRegistrationsProvider.overrideWith(
      (ref) async => registrations,
    ),
    pendingBookingInvitesProvider.overrideWith((ref) => Stream.value(const [])),
    pendingTournamentPartnerInvitesProvider.overrideWith(
      (ref) => Stream.value(partnerInvites),
    ),
    ongoingTournamentPartnerInvitesHomeProvider.overrideWith(
      (ref) => Stream.value(const []),
    ),
    pendingTournamentReviewsProvider.overrideWith(
      (ref) => openReviews?.call() ?? Stream.value(const []),
    ),
    athleteTrainingCentersDataProvider.overrideWith(
      (ref) async => const MyTrainingCentersData(),
    ),
    athleteLessonPlanViewsProvider.overrideWith(
      (ref) => Stream.value(const []),
    ),
    athleteOpenChargesProvider.overrideWith((ref) => charges),
    athleteTrainingsProvider.overrideWith((ref) => trainings),
    athleteEventDayContextProvider.overrideWith(
      (ref) async => AthleteEventDayContext(
        registrations: eventRegistrations,
        matchesByTournament: const {},
        now: pileNow,
      ),
    ),
    athleteFocusHomeTargetProvider.overrideWith(
      (ref) async => focus == null
          ? null
          : AthleteFocusHomeTarget(
              tournamentId: focus!.tournamentId,
              tournamentName: focus!.tournamentName,
            ),
    ),
    athleteNextMatchProvider.overrideWith((ref) async => focus),
    athleteCourtCallMatchProvider.overrideWith((ref) => Stream.value(null)),
    tournamentMatchCardsProvider.overrideWith(
      (ref, id) => cards ?? Stream.value(const []),
    ),
    discoveryTournamentsProvider.overrideWith(
      (ref) => Stream.value([pileTournament()]),
    ),
    homeBannerSlotProvider.overrideWith((ref) {
      bannerReads?.call();
      return HomeBannerSlot(HomeBannerFormat.carousel, [pileNews()]);
    }),
  ];
}
