import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/observability/analytics_service.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/domain/sand_rank/sand_rank_providers.dart';
import 'package:nexago_app/features/friendly_match/data/friendly_match_service.dart';
import 'package:nexago_app/features/friendly_match/domain/friendly_match_models.dart';
import 'package:nexago_app/features/friendly_match/domain/friendly_match_providers.dart';
import 'package:nexago_app/features/friendly_match/domain/hub/invite_hub_clock.dart';
import 'package:nexago_app/features/friendly_match/domain/hub/invite_ticket_view.dart';
import 'package:nexago_app/features/friendly_match/presentation/friendly_match_hub_page.dart';
import 'package:nexago_app/features/friendly_match/presentation/widgets/hub_ticket/ticket_card.dart';
import 'package:nexago_app/features/friendly_match/presentation/widgets/hub_ticket/ticket_mini.dart';

import '../../../support/recording_analytics.dart';
import 'hub_scenario.dart';

typedef HubMatches = AsyncValue<List<FriendlyMatch>>;

/// Os quatro grupos como os providers os entregam.
class HubGroups {
  const HubGroups({
    required this.received,
    required this.sent,
    required this.games,
    required this.history,
  });

  HubGroups.same(HubMatches value)
      : this(received: value, sent: value, games: value, history: value);

  final HubMatches received;
  final HubMatches sent;
  final HubMatches games;
  final HubMatches history;

  HubGroups copyWith({
    List<FriendlyMatch>? received,
    List<FriendlyMatch>? sent,
    List<FriendlyMatch>? games,
    List<FriendlyMatch>? history,
  }) =>
      HubGroups(
        received: received == null ? this.received : AsyncData(received),
        sent: sent == null ? this.sent : AsyncData(sent),
        games: games == null ? this.games : AsyncData(games),
        history: history == null ? this.history : AsyncData(history),
      );
}

final scenarioGroups = HubGroups(
  received: AsyncData(scenarioReceived),
  sent: AsyncData(scenarioSent),
  games: AsyncData(scenarioGames),
  history: AsyncData(scenarioHistory),
);
final emptyGroups = HubGroups.same(const AsyncData([]));
final loadingGroups = HubGroups.same(const AsyncLoading());
final failedGroups = HubGroups.same(
  AsyncError(Exception('permission-denied'), StackTrace.empty),
);

/// [dudaInvite] como o servidor o devolve depois de quem olha aceitar.
final dudaAccepted = _withViewerSlot(dudaInvite, FriendlySlotStatus.accepted);

FriendlyMatch _withViewerSlot(FriendlyMatch m, FriendlySlotStatus status) =>
    FriendlyMatch(
      id: m.id,
      organizerUid: m.organizerUid,
      organizerName: m.organizerName,
      slotsTotal: m.slotsTotal,
      slots: [
        for (final slot in m.slots)
          slot.uid == viewerUid
              ? FriendlyMatchSlot(
                  index: slot.index,
                  uid: slot.uid,
                  name: slot.name,
                  status: status,
                  scoreAtSend: slot.scoreAtSend,
                )
              : slot,
      ],
      participantUids: [...m.participantUids, viewerUid],
      pendingSlotUids: [
        for (final uid in m.pendingSlotUids)
          if (uid != viewerUid) uid,
      ],
      sport: m.sport,
      objective: m.objective,
      status: m.status,
      scheduledAt: m.scheduledAt,
      location: m.location,
      message: m.message,
      createdAt: m.createdAt,
    );

final _groupsProvider = StateProvider<HubGroups>((ref) => scenarioGroups);

class _User implements User {
  @override
  String get uid => viewerUid;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Serviço de mentira: anota as chamadas, pode falhar e pode demorar.
class FakeFriendlyMatchService implements FriendlyMatchService {
  final calls = <String>[];

  /// Erro lançado na próxima chamada.
  Object? failWith;

  /// Preenchido, segura a resposta até completar.
  Completer<void>? gate;
  bool checkInCompletes = false;

  Future<void> _record(String call) async {
    calls.add(call);
    await gate?.future;
    final failure = failWith;
    if (failure != null) throw failure;
  }

  @override
  Future<void> acceptInvite(String matchId, {DateTime? chosenTime}) =>
      _record('accept $matchId');

  @override
  Future<void> declineInvite(String matchId, {String? reason}) =>
      _record('decline $matchId');

  @override
  Future<void> counterInvite({
    required String matchId,
    required DateTime scheduledAt,
    List<DateTime> alternativeTimes = const [],
    FriendlyMatchLocation? location,
    String? message,
  }) =>
      _record('counter $matchId $scheduledAt ${message ?? '-'}');

  @override
  Future<void> fillOpenSlot({
    required String matchId,
    required int slotIndex,
    required String toUid,
  }) =>
      _record('fill $matchId $slotIndex $toUid');

  @override
  Future<bool> checkIn(String matchId) async {
    await _record('checkIn $matchId');
    return checkInCompletes;
  }

  @override
  Future<bool> submitReview({
    required String matchId,
    required String revieweeUid,
    required int stars,
    List<String> tags = const [],
    String? comment,
  }) async {
    await _record('review $matchId $revieweeUid $stars');
    return false;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A tela Convites dentro de um roteador que só anota para onde ela foi.
class HubHarness {
  HubHarness(this.tester);

  final WidgetTester tester;
  final service = FakeFriendlyMatchService();
  final analytics = RecordingAnalytics();
  final visits = <String>[];
  late ProviderContainer _container;

  Future<void> open({
    HubGroups? groups,
    Brightness brightness = Brightness.dark,
    bool reduceMotion = false,
    bool onlyPage = false,
    DateTime Function()? clock,
    List<Override> overrides = const [],
  }) async {
    final router = _router();
    addTearDown(router.dispose);
    _container = ProviderContainer(
      overrides: [
        ..._overrides(clock ?? () => scenarioNow),
        ...overrides,
      ],
    );
    addTearDown(_container.dispose);
    _container.read(_groupsProvider.notifier).state = groups ?? scenarioGroups;

    await tester.pumpWidget(
      RepaintBoundary(
        child: UncontrolledProviderScope(
          container: _container,
          child: MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme:
                brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
            routerConfig: router,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(disableAnimations: reduceMotion),
              child: AppTextScale(child: child ?? const SizedBox.shrink()),
            ),
          ),
        ),
      ),
    );
    // O push do celular abre a tela com `go`: sem nada atrás dela.
    if (onlyPage) {
      router.go(AppRoutes.friendlyMatchHub);
    } else {
      unawaited(router.push(AppRoutes.friendlyMatchHub));
    }
    await settle();
  }

  List<Override> _overrides(DateTime Function() clock) => [
        authProvider.overrideWith((ref) => Stream<User?>.value(_User())),
        friendlyMatchInboxProvider.overrideWith(
          (ref) => ref.watch(_groupsProvider).received,
        ),
        friendlyMatchOutboxProvider.overrideWith(
          (ref) => ref.watch(_groupsProvider).sent,
        ),
        friendlyMatchActiveProvider.overrideWith(
          (ref) => ref.watch(_groupsProvider).games.when(
                data: Stream.value,
                error: Stream.error,
                loading: () => const Stream.empty(),
              ),
        ),
        friendlyMatchHistoryProvider.overrideWith(
          (ref) => ref.watch(_groupsProvider).history,
        ),
        inviteHubClockProvider.overrideWithValue(clock),
        friendlyMatchServiceProvider.overrideWithValue(service),
        analyticsServiceProvider.overrideWithValue(analytics),
        sandRankEnabledProvider.overrideWith((ref) => Stream.value(false)),
      ];

  GoRouter _router() {
    GoRoute stop(String path) => GoRoute(
          path: path,
          builder: (_, state) {
            final visit = '${state.uri}';
            if (visits.lastOrNull != visit) visits.add(visit);
            return Scaffold(body: Text('destino $visit'));
          },
        );
    return GoRouter(
      initialLocation: '/inicio',
      routes: [
        GoRoute(
          path: '/inicio',
          builder: (_, _) => const Scaffold(body: Text('tela anterior')),
        ),
        GoRoute(
          path: AppRoutes.friendlyMatchHub,
          builder: (_, _) => const FriendlyMatchHubPage(),
        ),
        stop(AppRoutes.home),
        stop(AppRoutes.friendlyMatchDetail),
        stop(AppRoutes.athleteDiscover),
      ],
    );
  }

  /// O que os providers passam a entregar (o servidor respondeu).
  void emit(HubGroups groups) =>
      _container.read(_groupsProvider.notifier).state = groups;

  /// Sem `pumpAndSettle`: esqueleto e avisos podem animar para sempre.
  Future<void> settle([int milliseconds = 1000]) async {
    for (var elapsed = 0; elapsed < milliseconds; elapsed += 50) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> tap(Finder finder) async {
    await tester.tap(finder);
    await settle();
  }

  Future<void> goTo(InviteHubGroup group) => tap(tab(group));

  Finder get next => find.byKey(const Key('hub-next'));
  Finder get title => find.byKey(const Key('hub-title'));
  Finder get indicator => find.byKey(const Key('hub-indicator'));
  Finder tab(InviteHubGroup group) => find.byKey(Key('hub-tab-${group.name}'));
  Finder page(InviteHubGroup group) =>
      find.byKey(Key('hub-page-${group.name}'));
  Finder slot(InviteHubGroup group, String id) =>
      find.byKey(Key('hub-slot-${group.name}-$id'));

  Finder ticket(InviteHubGroup group, String id) => find.descendant(
        of: slot(group, id),
        matching: find.byType(InviteTicket),
      );
  Finder button(InviteHubGroup group, String id, String label) =>
      find.descendant(of: slot(group, id), matching: find.text(label));

  InviteTicket ticketWidget(InviteHubGroup group, String id) =>
      tester.widget<InviteTicket>(ticket(group, id));

  /// Os títulos dos bilhetes de um grupo, de cima para baixo.
  List<String> titles(InviteHubGroup group) => [
        for (final view in _views(group)) view.title,
      ];
  List<String> ids(InviteHubGroup group) => [
        for (final view in _views(group)) view.matchId,
      ];

  Iterable<InviteTicketView> _views(InviteHubGroup group) {
    Iterable<T> all<T extends Widget>() => tester.widgetList<T>(
          find.descendant(of: page(group), matching: find.byType(T)),
        );
    return group == InviteHubGroup.history
        ? all<InviteMiniTicket>().map((t) => t.view)
        : all<InviteTicket>().map((t) => t.view);
  }

  /// O grupo no meio da tela.
  InviteHubGroup get current {
    final width = tester.getSize(find.byType(FriendlyMatchHubPage)).width;
    return InviteHubGroup.values.firstWhere((group) {
      final finder = page(group);
      return finder.evaluate().isNotEmpty &&
          tester.getTopLeft(finder).dx.abs() < width / 2;
    });
  }

  Future<void> scrollBy(double dy) async {
    final size = tester.getSize(find.byType(FriendlyMatchHubPage));
    await tester.dragFrom(
      Offset(size.width / 2, size.height * 0.75),
      Offset(0, -dy),
    );
    await settle();
  }

  ScrollPosition positionOf(InviteHubGroup group) => tester
      .state<ScrollableState>(
        find
            .descendant(of: page(group), matching: find.byType(Scrollable))
            .first,
      )
      .position;
}
