import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/layout/nexa_bottom_nav_bar.dart';
import 'package:nexago_app/core/layout/nexa_shell_scaffold.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/arenas/domain/my_booking_item.dart';
import 'package:nexago_app/features/athlete/domain/athlete_notifications_providers.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/athlete/domain/athlete_shell_providers.dart';
import 'package:nexago_app/features/athlete/domain/gamification_models.dart';
import 'package:nexago_app/features/athlete/domain/gamification_providers.dart';
import 'package:nexago_app/features/athlete/domain/sand_rank/sand_rank_providers.dart';
import 'package:nexago_app/features/athlete/presentation/athlete_home_page.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/booking_details/booking_details_team_providers.dart';
import 'package:nexago_app/features/messages/application/messages_providers.dart';
import 'package:nexago_app/features/tournaments/domain/athlete_tournament_day_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';

import 'home_pile_body_test_support.dart';
import 'home_pile_shelf_test_support.dart';
import 'home_pile_sources_test_support.dart';
import 'home_pile_test_support.dart';

/// A Início inteira com dados inventados, dentro da casca com a barra de abas.

/// Sábado do torneio, 09:55.
final homeTournamentDay = DateTime(2026, 12, 26, 9, 55);

/// Reserva hoje, treino amanhã, cobrança, convite de dupla, avaliação e
/// inscrição: os seis cartões do desenho.
PileSources homeCommonDay() => PileSources(
  bookings: Stream.value([pileBooking()]),
  trainings: [pileTraining()],
  charges: [pileCharge()],
  partnerInvites: [pilePartnerInvite()],
  openReviews: () => Stream.value([pileReview(name: 'Circuito Verão')]),
  registrations: [pileThreeSteps()],
);

PileSources homeTournament({bool called = false}) {
  final match = pileMatch(
    time: homeTournamentDay.add(const Duration(minutes: 25)),
    queueStatus: called ? 'on_court' : 'waiting',
  );
  TournamentMatchCardTeamViewModel team(String a, String b) =>
      TournamentMatchCardTeamViewModel(
        displayName: '$a / $b',
        players: [
          for (final name in [a, b])
            TournamentMatchCardPlayerViewModel(
              initials: name[0],
              avatarColor: Colors.grey,
              name: name,
            ),
        ],
      );
  return PileSources(
    clock: () => homeTournamentDay,
    eventRegistrations: const [
      MyTournamentRegistration(
        registrationId: 'r1',
        tournamentId: 't1',
        tournamentName: 'Open de Verão',
        dateLabel: '',
        statusLabel: '',
        isPaid: true,
        categoryId: 'c1',
        teamId: 'eu',
      ),
    ],
    focus: AthleteNextMatch(
      match: match,
      tournamentId: 't1',
      tournamentName: 'Open de Verão',
      isCourtCall: called,
    ),
    cards: Stream.value([
      TournamentMatchCardViewModel(
        match: match,
        teamA: team('Caio', 'Duda'),
        teamB: team('Téo', 'Guga'),
      ),
    ]),
    trainings: [pileTraining(startAt: DateTime(2026, 12, 28, 7))],
    charges: [pileCharge()],
  );
}

/// Já jogou antes e não há nada pendente.
PileSources homeAllClear() =>
    PileSources(bookings: Stream.value([pileBooking(date: '2026-12-01')]));

PileSources homeNewAccount() => PileSources();

PileSources homeLoading() =>
    PileSources(bookings: StreamController<List<MyBookingItem>>().stream);

PileSources homeUnavailable() =>
    PileSources(bookings: Stream.error(StateError('sem rede')));

const homeAthlete = AthleteProfile(
  id: 'u1',
  name: 'Caio Brandão',
  city: '',
  level: '',
  sport: '',
);

GoRoute _destination(String path, {String? name}) => GoRoute(
  path: path,
  name: name,
  builder: (_, _) => Scaffold(body: Text('destino ${name ?? path}')),
);

/// Monta a página e deixa os dados chegarem. [inShell] falso tira a barra de
/// abas.
Future<ProviderContainer> pumpHomePage(
  WidgetTester tester, {
  required PileSources sources,
  ShelfScenario? shelf,
  Brightness brightness = Brightness.dark,
  bool inShell = true,
  int notifications = 0,
  int messages = 0,
  int xp = 30,
  List<Override> overrides = const [],
}) async {
  const page = AthleteHomePage();
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) =>
            inShell ? const HomeTestShell() : const Scaffold(body: page),
      ),
      _destination('/teste/casca', name: AppRouteNames.discover),
      _destination(
        '/teste/focus/:tournamentId',
        name: AppRouteNames.tournamentFocus,
      ),
      _destination('/teste/mensagens', name: AppRouteNames.athleteMessages),
      _destination('/teste/avisos', name: AppRouteNames.athleteNotifications),
      _destination('/teste/ranking', name: AppRouteNames.athleteRanking),
    ],
  );
  addTearDown(router.dispose);
  final container = ProviderContainer(
    overrides: [
      ...(shelf ?? ShelfScenario()).overrides,
      ...sources.overrides,
      if (shelf != null) ...shelf.catalogOverrides,
      athleteProfileProvider.overrideWith((ref) => Stream.value(homeAthlete)),
      gamificationSummaryProvider.overrideWith(
        (ref) => Stream.value(
          GamificationSummary(
            xp: xp,
            level: 1,
            streak: 0,
            totalGames: 0,
            lastGameDate: null,
            updatedAt: null,
          ),
        ),
      ),
      sandRankEnabledProvider.overrideWith((ref) => Stream.value(false)),
      sandRankCosmeticsProvider.overrideWith((ref) => const Stream.empty()),
      athleteUnreadNotificationsCountProvider.overrideWithValue(notifications),
      unreadMessagesCountProvider.overrideWithValue(messages),
      bookingDetailsTeamProvider.overrideWith(
        (ref, id) async => pileTeam(viewer: ('Caio Brandão', 'CB')),
      ),
      ...overrides,
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
        builder: (_, app) => AppTextScale(child: app ?? const SizedBox()),
        routerConfig: router,
      ),
    ),
  );
  await pumpHomeData(tester);
  return container;
}

/// Sessão, listas e marcas: um quadro por stream.
Future<void> pumpHomeData(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 1));
  }
}

/// Passa o tempo de uma transição sem `pumpAndSettle`, que não termina com a
/// mesa chamando (a borda do Focus respira) nem com o esqueleto.
Future<void> pumpHomeMotion(WidgetTester tester, [int milliseconds = 1600]) =>
    _frames(tester, milliseconds ~/ 16);

Future<void> _frames(WidgetTester tester, int count) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// A casca do atleta com a Início e outra aba qualquer, com o mesmo toque na
/// barra do app.
class HomeTestShell extends ConsumerWidget {
  const HomeTestShell({super.key});

  static const _tabs = [
    ('Início', Icons.home_outlined, Icons.home),
    ('Agenda', Icons.calendar_today_outlined, Icons.calendar_today),
    ('Jogar', Icons.stadium_outlined, Icons.stadium),
    ('Hub', Icons.emoji_events_outlined, Icons.emoji_events),
    ('Comunidade', Icons.diversity_2_outlined, Icons.diversity_2_rounded),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(athleteShellTabIndexProvider);
    return NexaShellScaffold(
      extendBody: true,
      body: IndexedStack(
        index: index == athleteShellHomeTabIndex ? 0 : 1,
        children: const [
          AthleteHomePage(),
          Center(child: Text('outra aba')),
        ],
      ),
      bottomNavigationBar: NexaBottomNavBar(
        currentIndex: index,
        onTap: (tab) {
          ref.read(athleteShellTabIndexProvider.notifier).state = tab;
          ref.read(athleteShellScrollRegistryProvider).scrollToTop(tab);
        },
        items: [
          for (final (label, icon, selected) in _tabs)
            NexaBottomNavItem(label: label, icon: icon, selectedIcon: selected),
        ],
      ),
    );
  }
}
