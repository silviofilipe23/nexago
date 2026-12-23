import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/data/gamification_service.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/athlete/domain/gamification_models.dart';
import 'package:nexago_app/features/athlete/domain/gamification_providers.dart';
import 'package:nexago_app/features/athlete/domain/tournament_access_providers.dart';
import 'package:nexago_app/features/organizer/domain/tournament_reviews/organizer_tournament_review_models.dart';
import 'package:nexago_app/features/organizer/domain/tournament_reviews/organizer_tournament_review_providers.dart';
import 'package:nexago_app/features/organizer_public_profile/domain/organizer_public_profile_models.dart';
import 'package:nexago_app/features/organizer_public_profile/domain/organizer_public_profile_providers.dart';
import 'package:nexago_app/features/prize_draw/application/prize_draw_providers.dart';
import 'package:nexago_app/features/prize_draw/domain/prize_draw.dart';
import 'package:nexago_app/features/tournament_voting/application/tournament_voting_providers.dart';
import 'package:nexago_app/features/tournament_voting/domain/tournament_voting.dart';
import 'package:nexago_app/features/tournaments/data/tournament_inscriptions_repository.dart';
import 'package:nexago_app/features/tournaments/data/tournament_spot_pass_repository.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_enrolled_athletes_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_enrolled_athletes_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_live_stream.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_review_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_review_providers.dart';
import 'package:nexago_app/features/tournaments/presentation/tournament_detail_page.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/live_stream/youtube_live_video.dart';

import 'tournament_poster_test_support.dart';

const pageManagerId = 'org1';

/// [base] com os campos que [posterTournament] não expõe.
TournamentDetail pageTournament(
  TournamentDetail base, {
  bool enrolledTeamsVisible = true,
  String? managerId = pageManagerId,
  TournamentLiveStream? liveStream,
}) => TournamentDetail(
  id: base.id,
  name: base.name,
  location: base.location,
  city: base.city,
  dateLabel: base.dateLabel,
  startDate: base.startDate,
  endDate: base.endDate,
  categories: base.categories,
  format: base.format,
  priceLabel: base.priceLabel,
  priceValue: base.priceValue,
  spotsLeft: base.spotsLeft,
  spotsTotal: base.spotsTotal,
  status: base.status,
  featured: base.featured,
  enrolledCount: base.enrolledCount,
  liveMatchesNow: base.liveMatchesNow,
  categoryOffers: base.categoryOffers,
  listingStatusRaw: base.listingStatusRaw,
  registrationOpensAt: base.registrationOpensAt,
  registrationClosesAt: base.registrationClosesAt,
  sport: base.sport,
  locationAddress: base.locationAddress,
  regulationsText: base.regulationsText,
  tournamentPrizes: base.tournamentPrizes,
  enrolledTeamsVisible: enrolledTeamsVisible,
  managerId: managerId,
  liveStream: liveStream,
);

const enrolledTeams = [
  TournamentEnrolledTeam(
    registrationId: 'r1',
    teamId: 'team-1',
    displayName: 'Bia Rocha / Lu Prado',
    members: [
      TournamentEnrolledTeamMember(uid: 'b', name: 'Bia Rocha', initials: 'BR'),
      TournamentEnrolledTeamMember(uid: 'l', name: 'Lu Prado', initials: 'LP'),
    ],
    categoryId: 'fem',
    categoryName: 'Feminino Iniciante',
  ),
];

const accessGranted = TournamentAccessState(
  canAccess: true,
  onboardingCompleted: true,
  isProfileComplete: true,
);

/// Tudo o que a página lê. O padrão é um visitante sem inscrição.
class PageData {
  PageData({
    this.tournament,
    this.tournamentStream,
    this.now,
    this.signedIn = true,
    this.registrations = const {},
    this.waitlist = const {},
    this.enrollment = const {},
    this.teamIds = const {},
    this.cards = const [],
    this.profile,
    this.access = accessGranted,
    this.organizerProfile,
    this.reputation,
    this.summary,
    this.invite,
    this.myReview,
    this.votingConfig,
    this.votingStandings = const {},
    this.prizeDraw,
    this.teamsStream,
  });

  final TournamentDetail? tournament;
  final Stream<TournamentDetail?> Function()? tournamentStream;

  /// Mutável: o teste adianta o relógio.
  DateTime? now;
  final bool signedIn;
  final Map<String, UserCategoryRegistration> registrations;
  final Map<String, bool> waitlist;

  /// Duplas inscritas por categoria.
  final Map<String, int> enrollment;
  final Map<String, String> teamIds;
  final List<TournamentMatchCardViewModel> cards;
  final AthleteProfile? profile;
  final TournamentAccessState access;
  final OrganizerPublicProfile? organizerProfile;
  final OrganizerReputation? reputation;
  final TournamentReviewSummary? summary;
  final TournamentReviewInvite? invite;
  final MyTournamentReview? myReview;
  final VotingConfig? votingConfig;
  final Map<String, VotingStandings> votingStandings;
  final PrizeDraw? prizeDraw;

  /// Padrão: [enrolledTeams].
  final Stream<List<TournamentEnrolledTeam>> Function()? teamsStream;

  /// O que a página assinou de fato.
  int tournamentReads = 0;
  int cardsReads = 0;
  int teamsReads = 0;
  int myReviewReads = 0;
  int organizerReads = 0;

  /// Cada build da página lê o relógio.
  int clockReads = 0;
  final missions = <String>[];

  DateTime clock() {
    clockReads++;
    return now ?? posterNow;
  }
}

List<Override> _overrides(PageData d) => [
  authProvider.overrideWith(
    (ref) => Stream.value(d.signedIn ? _FakeUser() : null),
  ),
  gamificationServiceProvider.overrideWithValue(_FakeMissions(d.missions)),
  tournamentDetailProvider.overrideWith((ref, id) {
    d.tournamentReads++;
    return d.tournamentStream?.call() ?? Stream.value(d.tournament);
  }),
  tournamentCategoryEnrollmentCountsProvider.overrideWith(
    (ref, id) => Stream.value(d.enrollment),
  ),
  tournamentUserRegistrationsByCategoryProvider.overrideWith(
    (ref, id) => Stream.value(d.registrations),
  ),
  tournamentUserWaitlistByCategoryProvider.overrideWith(
    (ref, id) => Stream.value(d.waitlist),
  ),
  tournamentUserTeamIdsByCategoryProvider.overrideWith(
    (ref, id) => Stream.value(d.teamIds),
  ),
  tournamentSpotPassCategoryIdsProvider.overrideWith(
    (ref, id) => Stream.value(const <String>{}),
  ),
  tournamentMatchCardsProvider.overrideWith((ref, id) {
    d.cardsReads++;
    return Stream.value(d.cards);
  }),
  athleteProfileProvider.overrideWith((ref) => Stream.value(d.profile)),
  tournamentAccessStateProvider.overrideWithValue(d.access),
  tournamentEnrolledTeamsProvider.overrideWith((ref, id) {
    d.teamsReads++;
    return d.teamsStream?.call() ?? Stream.value(enrolledTeams);
  }),
  tournamentOrganizerDisplayProvider.overrideWith((ref, id) => 'Ana Organiza'),
  organizerPublicProfileProvider.overrideWith((ref, id) {
    d.organizerReads++;
    return Stream.value(d.organizerProfile);
  }),
  organizerReputationProvider.overrideWith(
    (ref, id) => Stream.value(d.reputation),
  ),
  tournamentReviewSummaryProvider.overrideWith(
    (ref, id) => Stream.value(d.summary),
  ),
  tournamentReviewInviteProvider.overrideWith(
    (ref, id) => Stream.value(d.invite),
  ),
  myTournamentReviewProvider.overrideWith((ref, id) async {
    d.myReviewReads++;
    return d.myReview;
  }),
  prizeDrawProvider.overrideWith((ref, id) => Stream.value(d.prizeDraw)),
  prizeDrawEntryProvider.overrideWith((ref, id) => Stream.value(null)),
  votingConfigProvider.overrideWith((ref, id) => Stream.value(d.votingConfig)),
  votingStandingsByCategoryProvider.overrideWith(
    (ref, id) => Stream.value(d.votingStandings),
  ),
  liveStreamVideoBuilderProvider.overrideWithValue(
    (context, {required videoId, required autoplay}) => const SizedBox.shrink(),
  ),
];

/// Rotas de verdade (caminho e nome), com um destino que escreve onde caiu.
const _destinations = <String, String>{
  AppRouteNames.tournamentCategories: AppRoutes.tournamentCategories,
  AppRouteNames.tournamentCategoryView: AppRoutes.tournamentCategoryView,
  AppRouteNames.tournamentGroupView: AppRoutes.tournamentGroupView,
  AppRouteNames.tournamentRegistration: AppRoutes.tournamentRegistration,
  AppRouteNames.tournamentFocus: AppRoutes.tournamentFocus,
  AppRouteNames.tournamentReview: AppRoutes.tournamentReview,
  AppRouteNames.tournamentMyRegistration: AppRoutes.tournamentMyRegistration,
  AppRouteNames.tournamentEnrolledAthletes:
      AppRoutes.tournamentEnrolledAthletes,
  AppRouteNames.teamProfile: AppRoutes.teamProfile,
  AppRouteNames.tournamentPredictions: AppRoutes.tournamentPredictions,
  AppRouteNames.tournamentPodium: AppRoutes.tournamentPodium,
  AppRouteNames.tournamentPrizeDraw: AppRoutes.tournamentPrizeDraw,
  AppRouteNames.publicMatchLive: AppRoutes.publicMatchLive,
  AppRouteNames.organizerPublicProfile: AppRoutes.organizerPublicProfile,
  AppRouteNames.athleteCompleteProfile: AppRoutes.athleteCompleteProfile,
  AppRouteNames.athleteOnboardingWelcome: AppRoutes.athleteOnboardingWelcome,
  AppRouteNames.tournamentDiscoveryList: AppRoutes.tournamentDiscoveryList,
};

typedef PageHarness = ({GoRouter router, PageData data});

/// Onde a navegação está agora, com a query.
String locationOf(PageHarness page) =>
    page.router.routerDelegate.currentConfiguration.last.matchedLocation;

Map<String, String> queryOf(PageHarness page) {
  final last = page.router.routerDelegate.currentConfiguration.last;
  return last is ImperativeRouteMatch
      ? last.matches.uri.queryParameters
      : page.router.routerDelegate.currentConfiguration.uri.queryParameters;
}

GoRouter _router(PageData data, {required bool pushed}) => GoRouter(
  initialLocation: pushed ? '/origem' : '/torneios/t1',
  routes: [
    GoRoute(path: '/origem', builder: (_, _) => const Text('origem')),
    GoRoute(
      path: AppRoutes.tournamentDetail,
      name: AppRouteNames.tournamentDetail,
      builder: (_, state) => TournamentDetailPage(
        tournamentId: state.pathParameters['tournamentId']!,
        clock: data.clock,
      ),
    ),
    for (final MapEntry(key: name, value: path) in _destinations.entries)
      GoRoute(
        path: path,
        name: name,
        builder: (_, _) => Scaffold(body: Text('destino $name')),
      ),
  ],
);

Future<PageHarness> pumpDetailPage(
  WidgetTester tester,
  PageData data, {
  ThemeData? theme,
  Size size = const Size(390, 844),
  double textScale = 1,
  bool pushed = false,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  addTearDown(tester.view.reset);
  final router = _router(data, pushed: pushed);
  addTearDown(router.dispose);
  const insets = EdgeInsets.only(top: 47, bottom: 34);
  await tester.pumpWidget(
    ProviderScope(
      overrides: _overrides(data),
      child: MaterialApp.router(
        theme: theme ?? AppTheme.dark,
        debugShowCheckedModeBanner: false,
        routerConfig: router,
        builder: (context, app) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            padding: insets,
            viewPadding: insets,
            disableAnimations: true,
          ),
          child: app!,
        ),
      ),
    ),
  );
  if (pushed) {
    unawaited(router.push('/torneios/t1'));
    await tester.pump();
  }
  await settle(tester);
  // Desmonta antes do fim: timer do dia do evento não pode sobrar.
  addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
  return (router: router, data: data);
}

/// Alguns quadros, sem `pumpAndSettle`: no dia do evento há um relógio vivo.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

/// Leva [target] ao meio da tela, longe da barra de ação.
Future<void> reveal(WidgetTester tester, Finder target) async {
  await Scrollable.ensureVisible(tester.element(target), alignment: 0.5);
  await settle(tester);
}

Future<void> tapOn(WidgetTester tester, Finder target) async {
  await reveal(tester, target);
  await tester.tap(target);
  await settle(tester);
}

class _FakeUser implements User {
  @override
  String get uid => 'u-me';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeMissions implements GamificationService {
  _FakeMissions(this.calls);

  final List<String> calls;

  @override
  Future<GamificationFeedback?> onExploreTournament({
    required String userId,
  }) async {
    calls.add(userId);
    return null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
