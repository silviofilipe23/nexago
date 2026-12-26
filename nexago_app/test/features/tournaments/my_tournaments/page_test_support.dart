import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/domain/athlete_podiums.dart';
import 'package:nexago_app/features/athlete/domain/athlete_public_profile_providers.dart';
import 'package:nexago_app/features/organizer/domain/tournament_staff/my_tournament_staff_providers.dart';
import 'package:nexago_app/features/organizer/domain/tournament_staff/tournament_staff_models.dart';
import 'package:nexago_app/features/ranking/domain/ranking_providers.dart';
import 'package:nexago_app/features/tournaments/data/my_tournament_registrations_repository.dart';
import 'package:nexago_app/features/tournaments/data/tournament_partner_invite_service.dart';
import 'package:nexago_app/features/tournaments/domain/athlete_tournament_day_logic.dart';
import 'package:nexago_app/features/tournaments/domain/athlete_tournament_day_providers.dart';
import 'package:nexago_app/features/tournaments/domain/compete_hub_models.dart';
import 'package:nexago_app/features/tournaments/domain/my_tournaments_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_set.dart';
import 'package:nexago_app/features/tournaments/presentation/my_tournaments_page.dart';

/// Quinta, 7 de janeiro de 2027, 12h em São Paulo: faltam 9 dias para a Copa.
final clock = DateTime.utc(2027, 1, 7, 15);

/// Dia da Copa Verão.
final eventDay = DateTime.utc(2027, 1, 16, 17);

MyTournamentRegistration registration(
  String id,
  String name, {
  DateTime? start,
  DateTime? end,
  String place = '',
  String category = 'Masculino C',
  String status = 'Confirmado',
  bool paid = false,
  bool partial = false,
  bool partnerPending = false,
  bool waitlist = false,
  bool reserved = false,
  String? team,
  String dateLabel = '',
  TournamentListingStatus? listing = TournamentListingStatus.open,
}) => MyTournamentRegistration(
  registrationId: id,
  tournamentId: 't-$id',
  tournamentName: name,
  dateLabel: dateLabel,
  statusLabel: status,
  isPaid: paid,
  hasPartialPayment: partial,
  partnerPending: partnerPending,
  isWaitlist: waitlist,
  athleteHasReserved: reserved,
  categoryId: 'c-$id',
  category: TournamentCategoryOffer(id: 'c-$id', name: category, entryFee: 120),
  startDate: start,
  endDate: end,
  locationLine: place,
  listingStatus: listing,
  teamId: 'team-$id',
  teamName: team,
);

DateTime day(int year, int month, int day) => DateTime.utc(year, month, day);

final copa = registration(
  'copa',
  'Copa Verão de Beach Tennis',
  start: day(2027, 1, 16),
  end: day(2027, 1, 17),
  place: 'Arena Beira Lago · Brasília',
  paid: true,
);
final liga = registration(
  'liga',
  'Liga nexaGO · 3ª etapa',
  start: day(2027, 1, 30),
  place: 'Arena Ponta Norte · Brasília',
  category: 'Misto B',
  status: 'Pagamento pendente',
);
final openVolei = registration(
  'open',
  'Open de Vôlei de Praia',
  start: day(2027, 2, 13),
  place: 'Praia do Cerrado · Goiânia',
  status: 'Pagamento pendente',
  partnerPending: true,
);
final outono = registration(
  'outono',
  'Circuito de Outono',
  start: day(2027, 3, 20),
  place: 'Arena Sul · Brasília',
  status: 'Na fila',
  waitlist: true,
);

/// Etapas do mesmo circuito só se distinguem pelo fim do nome.
const circuit = 'Circuito Brasileiro de Beach Tennis · 3ª etapa';

/// O mesmo nome longo no palco, na lista e no histórico.
final longNames = [
  registration(
    'longo-palco',
    circuit,
    start: day(2027, 1, 16),
    end: day(2027, 1, 17),
    place: 'Arena Beira Lago · Brasília',
    category: 'Masculino Intermediário',
    paid: true,
  ),
  registration(
    'longo-lista',
    circuit,
    start: day(2027, 1, 30),
    place: 'Arena Ponta Norte · Brasília',
    category: 'Misto B',
    status: 'Pagamento pendente',
  ),
  _past('longo-antigo', circuit, day(2026, 11, 28), 'Misto B'),
  _past('primavera', circuit, day(2026, 11, 14), 'Masculino C'),
];

MyTournamentRegistration _past(
  String id,
  String name,
  DateTime start,
  String category,
) => registration(
  id,
  name,
  start: start,
  category: category,
  paid: true,
  listing: TournamentListingStatus.completed,
);

final history = [
  _past('liga2', 'Liga nexaGO · 2ª etapa', day(2026, 11, 28), 'Misto B'),
  _past('primavera', 'Copa Primavera', day(2026, 11, 14), 'Masculino C'),
  _past('liga1', 'Liga nexaGO · 1ª etapa', day(2026, 10, 24), 'Misto B'),
  _past('areias', 'Open das Areias', day(2026, 9, 19), 'Masculino C'),
  _past('inverno', 'Copa de Inverno', day(2026, 7, 11), 'Masculino D'),
];

final everything = [copa, liga, openVolei, outono, ...history];

AthletePodium _podium(String id, int place) => AthletePodium(
  tournamentId: 't-$id',
  tournamentName: id,
  place: place,
  year: 2026,
  categoryId: 'c-$id',
);

final podiums = [
  _podium('liga2', 3),
  _podium('primavera', 1),
  _podium('areias', 2),
];

TournamentMatch match(
  String id, {
  String status = 'scheduled',
  String type = 'pool',
  String queue = '',
  String court = '3',
  String mine = 'team-copa',
  String? opponents,
  DateTime? at,
  (int, int)? set,
  int number = 1,
}) => TournamentMatch(
  id: id,
  tournamentId: 't-copa',
  categoryId: 'c-copa',
  round: 1,
  matchType: type,
  poolId: type == 'pool' ? 'B' : '',
  teamAId: mine,
  teamBId: 'other-$id',
  status: status,
  resultA: '',
  resultB: '',
  isGroupMatch: type == 'pool',
  matchNumber: number,
  queueStatus: queue,
  courtName: court,
  scheduleTime: at,
  dayKey: '2027-01-16',
  teamADescription: opponents == null ? null : '2º do Grupo B',
  teamBDescription: opponents,
  sets: [if (set != null) TournamentMatchSet(a: set.$1, b: set.$2)],
  winnerId: set == null
      ? null
      : set.$1 > set.$2
      ? mine
      : 'other-$id',
  bestOf: 1,
);

final playedToday = [
  match(
    'm1',
    status: 'completed',
    set: (6, 3),
    at: DateTime.utc(2027, 1, 16, 12),
    number: 1,
  ),
  match(
    'm2',
    status: 'completed',
    set: (4, 6),
    at: DateTime.utc(2027, 1, 16, 13),
    number: 2,
  ),
  match(
    'm3',
    status: 'completed',
    set: (6, 2),
    at: DateTime.utc(2027, 1, 16, 14),
    number: 3,
  ),
];

/// Quartas de final às 14:30 na quadra 3. Os lados vêm como a chave os
/// descreve; nome de atleta não está no documento da partida.
TournamentMatch quarterFinal({String queue = '', String court = '3'}) => match(
  'm9',
  type: 'knockout',
  queue: queue,
  court: court,
  opponents: '1º do Grupo A',
  at: DateTime.utc(2027, 1, 16, 17, 30),
  number: 9,
);

/// As outras três quartas, para a fase ter nome.
final otherQuarters = [
  for (var i = 10; i < 13; i++)
    match('m$i', type: 'knockout', mine: 'team-$i', number: i),
];

AthleteNextMatch nextOf(
  TournamentMatch m, {
  bool call = false,
  String name = 'Copa Verão',
}) => AthleteNextMatch(
  match: m,
  tournamentId: 't-copa',
  tournamentName: name,
  isCourtCall: call,
);

const scorerEntry = MyTournamentStaffEntry(
  tournamentId: 'op-1',
  role: TournamentStaffRole.scorer,
  status: 'active',
  tournamentName: 'Copa Bairro',
);
const managerEntry = MyTournamentStaffEntry(
  tournamentId: 'op-2',
  role: TournamentStaffRole.manager,
  status: 'active',
  tournamentName: 'Torneio da Vila',
);

DiscoveryTournament openTournament(String id, String name) =>
    DiscoveryTournament(
      id: id,
      name: name,
      location: 'Arena Beira Lago',
      city: 'Brasília',
      dateLabel: '6 fev',
      startDate: day(2027, 2, 6),
      categories: const [],
      format: TournamentFormat.dupla,
      priceLabel: r'R$ 120',
      priceValue: 120,
      spotsLeft: 12,
      spotsTotal: 32,
      featured: false,
      enrolledCount: 20,
      liveMatchesNow: 0,
      status: TournamentListingStatus.open,
    );

class _User implements User {
  @override
  String get uid => 'me';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Cancela de mentira: guarda os ids e tira a inscrição da lista.
class FakeInviteService implements TournamentPartnerInviteService {
  FakeInviteService(this._harness);

  final PageHarness _harness;
  final cancelled = <String>[];
  String? failWith;

  @override
  Future<void> cancelRegistration(String registrationId) async {
    cancelled.add(registrationId);
    final message = failWith;
    if (message != null) throw TournamentPartnerInviteException(message);
    _harness.registrations.removeWhere(
      (r) => r.registrationId == registrationId,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A página dentro de um roteador que só anota para onde ela foi.
class PageHarness {
  PageHarness(this.tester);

  final WidgetTester tester;
  late final invites = FakeInviteService(this);
  final visits = <String>[];
  List<MyTournamentRegistration> registrations = [];
  final courtCalls = StreamController<AthleteNextMatch?>.broadcast();
  int podiumReads = 0;
  Object? error;

  Future<void> open({
    List<MyTournamentRegistration>? registrations,
    DateTime? now,
    AthleteNextMatch? call,
    AthleteNextMatch? next,
    List<TournamentMatch> matches = const [],
    int points = 1100,
    List<AthletePodium>? podiumList,
    List<MyTournamentStaffEntry> staff = const [],
    List<DiscoveryTournament> discovery = const [],
    Object? error,
    bool pending = false,
    Brightness brightness = Brightness.dark,
    bool reduceMotion = true,
  }) async {
    this.registrations = [...(registrations ?? everything)];
    this.error = error;
    addTearDown(courtCalls.close);

    GoRoute stop(String name, String path) => GoRoute(
      name: name,
      path: path,
      builder: (_, state) {
        final visit = '$name ${state.uri}';
        if (visits.lastOrNull != visit) visits.add(visit);
        return Scaffold(body: Text('destino $name'));
      },
    );
    final router = GoRouter(
      initialLocation: '/mine',
      routes: [
        GoRoute(path: '/mine', builder: (_, _) => const MyTournamentsPage()),
        stop(AppRouteNames.tournamentDetail, '/detail/:tournamentId'),
        stop(AppRouteNames.tournamentRegistration, '/register/:tournamentId'),
        stop(AppRouteNames.tournamentDiscoveryList, '/explore'),
        stop(AppRouteNames.publicMatchLive, '/live/:tournamentId/:matchId'),
        stop(AppRouteNames.organizerTournamentDetail, '/org/:tournamentId'),
        stop(
          AppRouteNames.organizerTournamentOperations,
          '/org/:tournamentId/ops',
        ),
        GoRoute(
          path: AppRoutes.discover,
          builder: (_, _) => const Scaffold(body: Text('destino discover')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      RepaintBoundary(
        child: ProviderScope(
          overrides: [
            authProvider.overrideWith((ref) => Stream<User?>.value(_User())),
            myTournamentsClockProvider.overrideWithValue(() => now ?? clock),
            myTournamentRegistrationsProvider.overrideWith((ref) {
              if (pending) return const Stream.empty();
              final failure = this.error;
              return failure != null
                  ? Stream.error(failure)
                  : Stream.value([...this.registrations]);
            }),
            discoveryTournamentsProvider.overrideWith(
              (ref) => Stream.value(discovery),
            ),
            competeHubUserRankingProvider.overrideWith(
              (ref) async => CompeteHubUserRanking(
                rank: 12,
                seasonLabel: 'TEMPORADA 2026',
                subtitle: '',
                points: points,
                tournamentsCount: 5,
              ),
            ),
            athletePodiumsProvider.overrideWith((ref, uid) async {
              podiumReads++;
              return podiumList ?? podiums;
            }),
            athleteCourtCallMatchProvider.overrideWith((ref) async* {
              yield call;
              yield* courtCalls.stream;
            }),
            athleteNextMatchProvider.overrideWith((ref) async => next),
            athleteEventDayContextProvider.overrideWith(
              (ref) async => AthleteEventDayContext(
                registrations: [copa],
                matchesByTournament: {'t-copa': matches},
                now: now ?? clock,
              ),
            ),
            myTournamentStaffEntriesProvider.overrideWith(
              (ref) => Stream.value(staff),
            ),
            tournamentPartnerInviteServiceProvider.overrideWithValue(invites),
          ],
          child: MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme: brightness == Brightness.dark
                ? AppTheme.dark
                : AppTheme.light,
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
    await settle();
  }

  /// Sem `pumpAndSettle`: a chamada de quadra pulsa para sempre.
  Future<void> settle([int milliseconds = 1200]) async {
    for (var elapsed = 0; elapsed < milliseconds; elapsed += 50) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> tap(Finder finder) async {
    await tester.tap(finder);
    await settle();
  }

  Future<void> goToHistory() =>
      tap(find.byKey(const Key('my-tournaments-tab-completed')));

  Future<void> scrollBy(double dy) async {
    await tester.dragFrom(const Offset(195, 560), Offset(0, -dy));
    await settle();
  }

  Finder row(String id) => find.byKey(ValueKey('my-tournaments-row-$id'));
  Finder action(String id) => find.byKey(Key('my-tournaments-action-$id'));
  Finder more(String id) => find.byKey(Key('my-tournaments-more-$id'));
}
