import 'dart:io';

import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/layout/nexa_bottom_nav_bar.dart';
import 'package:nexago_app/core/layout/nexa_shell_scaffold.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/arenas/domain/my_booking_item.dart';
import 'package:nexago_app/features/arenas/domain/my_bookings_providers.dart';
import 'package:nexago_app/features/athlete/data/arena_review_prompt_store.dart';
import 'package:nexago_app/features/athlete/data/class_agenda_repository.dart';
import 'package:nexago_app/features/athlete/domain/agenda/agenda_clock_provider.dart';
import 'package:nexago_app/features/athlete/domain/agenda/agenda_pendencies.dart';
import 'package:nexago_app/features/athlete/domain/agenda/athlete_agenda_models.dart';
import 'package:nexago_app/features/athlete/domain/agenda/athlete_agenda_providers.dart';
import 'package:nexago_app/features/athlete/domain/arena_review.dart';
import 'package:nexago_app/features/athlete/domain/arena_review_providers.dart';
import 'package:nexago_app/features/athlete/domain/athlete_notifications_providers.dart';
import 'package:nexago_app/features/athlete/domain/athlete_shell_providers.dart';
import 'package:nexago_app/features/athlete/presentation/athlete_agenda_page.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/arena_review/arena_review_route.dart';
import 'package:nexago_app/features/schedule_plans/application/schedule_plans_providers.dart';
import 'package:nexago_app/features/tournaments/domain/athlete_tournament_day_logic.dart';

import 'agenda_pass_card_test_support.dart';
import 'agenda_pass_test_support.dart';
import 'agenda_pendency_test_support.dart';

/// Apoio dos testes da tela da Agenda inteira (passe, pilha, folha e ações).

/// Repositório de aulas vazio: a tela não depende dele nestes cenários.
class EmptyClassAgendaRepository implements ClassAgendaRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => Future.value(const []);
}

/// Dispensas do convite de avaliação, em memória.
class FakeReviewPromptStore implements ArenaReviewPromptStore {
  final ids = <String>{};

  @override
  Future<Set<String>> dismissed(String uid) async => {...ids};

  @override
  Future<void> dismiss(String uid, String bookingId) async =>
      ids.add(bookingId);
}

const _noCounts = AthleteAgendaFilterCounts(
  all: 0,
  rentals: 0,
  trainings: 0,
  tournaments: 0,
  challenges: 0,
);
const _noSummary = AthleteAgendaDaySummary(
  totalToday: 0,
  rentalsToday: 0,
  tournamentsToday: 0,
  challengesToday: 0,
);

GoRoute _destination(String path, String name) => GoRoute(
  path: path,
  name: name,
  builder: (_, state) => Scaffold(body: Text('destino $name')),
);

/// Troca os compromissos com a tela já montada (os dados chegam em etapas).
/// `null` = os que o teste passou a [pumpAgendaPage].
final agendaTestItems = StateProvider<List<AthleteAgendaItem>?>((ref) => null);

/// Liga para o stream das reservas passar a falhar.
final agendaTestBookingsFail = StateProvider<bool>((ref) => false);

/// Monta a Agenda com dados de teste. [inShell] põe a barra de abas em volta,
/// como no app (a tela desenha por baixo dela).
Future<ProviderContainer> pumpAgendaPage(
  WidgetTester tester, {
  List<AthleteAgendaItem> items = const [],
  List<AgendaPendency> pendencies = const [],
  PendingArenaReview? review,

  /// A reserva seguinte da fila de avaliação.
  PendingArenaReview? nextReview,
  List<Override> overrides = const [],
  Stream<List<MyBookingItem>>? bookings,
  DateTime? now,

  /// Relógio que anda durante o teste; sem ele vale [now], parado.
  DateTime Function()? clock,
  int unread = 0,
  int planSubscriptions = 0,
  int freeArenas = 0,
  AthleteNextMatch? nextMatch,
  Brightness brightness = Brightness.dark,
  bool inShell = false,
}) async {
  const page = AthleteAgendaPage();
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => inShell ? _shell(page) : const Scaffold(body: page),
      ),
      // Os atalhos "Reservar" e "Ver torneios" trocam de aba e voltam à casca.
      _destination('/teste/casca', AppRouteNames.discover),
      _destination('/teste/notificacoes', AppRouteNames.athleteNotifications),
      _destination('/teste/espera', AppRouteNames.athleteWaitlist),
      _destination('/teste/calendario', AppRouteNames.athleteCalendarSync),
      _destination('/teste/treinos', AppRouteNames.athleteTrainings),
      _destination('/teste/bora-jogar', AppRouteNames.friendlyMatchHub),
      _destination(
        '/teste/torneio/:tournamentId',
        AppRouteNames.tournamentDetail,
      ),
      _destination(
        '/teste/chave/:tournamentId/:categoryId',
        AppRouteNames.tournamentDoubleEliminationBracket,
      ),
      // A tela de verdade: a passagem da ilha para ela também se testa.
      GoRoute(
        path: AppRoutes.bookingArenaReview,
        name: AppRouteNames.bookingArenaReview,
        pageBuilder: buildArenaReviewPage,
      ),
      _destination(
        '/teste/convite/:inviteId',
        AppRouteNames.tournamentPartnerInvite,
      ),
      GoRoute(
        path: AppRoutes.clubSession,
        builder: (_, _) => const Scaffold(body: Text('destino clubinho')),
      ),
      GoRoute(
        path: AppRoutes.friendlyMatchDetail,
        builder: (_, _) => const Scaffold(body: Text('destino bora jogar')),
      ),
    ],
  );
  addTearDown(router.dispose);

  final fixedNow = now ?? agendaPassTestNow;
  final container = ProviderContainer(
    overrides: [
      authProvider.overrideWith((ref) => Stream.value(MockUser(uid: 'u1'))),
      classAgendaRepositoryProvider.overrideWithValue(
        EmptyClassAgendaRepository(),
      ),
      myBookingsStreamProvider.overrideWith(
        (ref) => ref.watch(agendaTestBookingsFail)
            ? Stream.error(const SocketException('Failed host lookup'))
            : bookings ?? Stream.value(const []),
      ),
      athleteAgendaItemsProvider.overrideWith(
        (ref) => AthleteAgendaPageState(
          allItems: ref.watch(agendaTestItems) ?? items,
          summary: _noSummary,
          filterCounts: _noCounts,
        ),
      ),
      athleteUnreadNotificationsCountProvider.overrideWith((ref) => unread),
      agendaClockProvider.overrideWithValue(clock ?? () => fixedNow),
      myLiveScheduleSubscriptionsCountProvider.overrideWith(
        (ref) => Stream.value(planSubscriptions),
      ),
      ...agendaPendencyOverrides(
        pendencies: pendencies,
        review: review,
        nextReview: nextReview,
      ),
      ...agendaPassOverrides(
        forecast: agendaPassDryForecast,
        freeArenas: freeArenas,
        nextMatch: nextMatch,
      ),
      ...agendaActionOverrides(),
      arenaReviewPromptStoreProvider.overrideWithValue(
        FakeReviewPromptStore(),
      ),
      arenaBookingReviewStatusProvider.overrideWith(
        (ref, id) async => ArenaBookingReviewStatus.notReviewed,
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
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  return container;
}

/// Abre a agenda inteira (a folha) pelo toque em "Todos os N".
Future<void> openAgendaSheet(WidgetTester tester) async {
  await tester.tap(find.textContaining('Todos os'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 100));
}

Widget _shell(Widget page) => NexaShellScaffold(
  extendBody: true,
  body: page,
  bottomNavigationBar: NexaBottomNavBar(
    currentIndex: athleteShellAgendaTabIndex,
    onTap: (_) {},
    items: const [
      NexaBottomNavItem(
        label: 'Início',
        icon: Icons.home_outlined,
        selectedIcon: Icons.home,
      ),
      NexaBottomNavItem(
        label: 'Agenda',
        icon: Icons.calendar_today_outlined,
        selectedIcon: Icons.calendar_today,
      ),
      NexaBottomNavItem(
        label: 'Jogar',
        icon: Icons.stadium_outlined,
        selectedIcon: Icons.stadium,
      ),
      NexaBottomNavItem(
        label: 'Hub',
        icon: Icons.emoji_events_outlined,
        selectedIcon: Icons.emoji_events,
      ),
      NexaBottomNavItem(
        label: 'Comunidade',
        icon: Icons.diversity_2_outlined,
        selectedIcon: Icons.diversity_2_rounded,
      ),
    ],
  ),
);
