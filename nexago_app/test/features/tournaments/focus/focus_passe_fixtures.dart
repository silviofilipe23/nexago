import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/data/tournament_announcements_repository.dart';
import 'package:nexago_app/features/tournaments/data/tournament_inscriptions_repository.dart';
import 'package:nexago_app/features/tournaments/domain/focus/focus_providers.dart';
import 'package:nexago_app/features/tournaments/domain/koc/koc_round_state.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/tournament_predictions_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_set.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/focus_shell_page.dart';

/// O dia de um atleta no grupo B, com o torneio e os nomes do canvas "Passe".

const myTeam = 'meu-time';

TournamentDetail passeTournament({
  String name = 'Open Goiânia Beach',
  String categoryName = 'Masculino C',
  String bracketFormat = '',
  List<TournamentCategoryOffer> otherOffers = const [],
}) {
  final today = DateTime.now();
  return TournamentDetail(
    id: 't1',
    name: name,
    location: 'Arena X',
    city: 'Goiânia',
    dateLabel: '',
    startDate: today,
    endDate: today,
    categories: const [TournamentGenderCat.m],
    format: TournamentFormat.dupla,
    priceLabel: r'R$ 90',
    priceValue: 90,
    spotsLeft: 10,
    spotsTotal: 32,
    status: TournamentListingStatus.live,
    featured: false,
    enrolledCount: 0,
    liveMatchesNow: 0,
    categoryOffers: [
      TournamentCategoryOffer(
        id: 'cat',
        name: categoryName,
        entryFee: 90,
        bracketFormat: bracketFormat,
      ),
      ...otherOffers,
    ],
  );
}

TournamentMatchCardTeamViewModel duo(List<String> names) =>
    TournamentMatchCardTeamViewModel(
      displayName: names.isEmpty ? '' : names.join(' / '),
      players: [
        for (final n in names)
          TournamentMatchCardPlayerViewModel(
            initials: n.substring(0, 1),
            avatarColor: const Color(0xFF00FF88),
            name: n,
          ),
      ],
    );

const _mine = ['Lucas', 'Caio'];

TournamentMatchCardViewModel passeMatch(
  String id, {
  List<String> mine = _mine,
  List<String> rival = const ['Rafa', 'Leo'],
  int number = 14,
  int round = 3,
  String poolId = 'B',
  String status = 'Scheduled',
  DateTime? at,
  DateTime? startedAt,
  DateTime? endedAt,
  String? court,
  String queue = '',
  String checkIn = '',
  List<(int, int)> sets = const [],
  int? currentSet,
  bool? won,
  String serving = '',
  bool involvesMe = true,
  String categoryId = 'cat',
  String? matchType,
}) {
  final rivalId = rival.isEmpty ? '' : 'rival-$id';
  final setsA = sets.where((s) => s.$1 > s.$2).length;
  final setsB = sets.where((s) => s.$2 > s.$1).length;
  return TournamentMatchCardViewModel(
    match: TournamentMatch(
      id: id,
      tournamentId: 't1',
      categoryId: categoryId,
      round: round,
      matchType: matchType ?? (poolId.isEmpty ? 'WB' : 'Group'),
      poolId: poolId,
      teamAId: involvesMe ? myTeam : '',
      teamBId: rivalId,
      status: status,
      resultA: '$setsA',
      resultB: '$setsB',
      isGroupMatch: poolId.isNotEmpty,
      matchNumber: number,
      sets: [for (final s in sets) TournamentMatchSet(a: s.$1, b: s.$2)],
      currentSetIndex: currentSet,
      winnerId: won == null ? null : (won ? myTeam : rivalId),
      scheduleTime: at?.toUtc(),
      matchStartedAt: startedAt?.toUtc(),
      matchEndedAt: endedAt?.toUtc(),
      courtName: court,
      queueStatus: queue,
      checkInTeamAStatus: checkIn,
      servingTeamId: serving,
    ),
    teamA: duo(involvesMe ? mine : const []),
    teamB: duo(rival),
  );
}

/// Rodada King of the Court em andamento, com o relógio pausado em 5:00 para não
/// depender da hora do teste.
const kocRound = KocRoundState(
  teamIds: ['k1', 'k2', 'k3', 'k4'],
  kingTeamId: 'k1',
  challengerTeamId: 'k2',
  queue: ['k3', 'k4'],
  points: {'k1': 5, 'k2': 3, 'k3': 3, 'k4': 1},
  crowns: {},
  rallies: 12,
  servingTeamId: 'k2',
  clock: KocClock(endsAtMs: 1300000, durationSec: 900, pausedAtMs: 1000000),
  standings: [],
  qualifiersPerRound: 2,
  configuredDurationSec: 900,
);

final kocMatch = passeMatch(
  'koc',
  status: 'In Progress',
  court: 'Quadra 2',
  at: DateTime.now(),
).match;

/// Uma vitória e uma derrota, horas atrás.
List<TournamentMatchCardViewModel> passePast() {
  final now = DateTime.now();
  return [
    passeMatch(
      'p1',
      rival: const ['Téo', 'Guga'],
      number: 3,
      round: 1,
      status: 'Completed',
      at: now.subtract(const Duration(minutes: 170)),
      startedAt: now.subtract(const Duration(minutes: 168)),
      endedAt: now.subtract(const Duration(minutes: 130)),
      sets: const [(21, 15), (21, 18)],
      won: true,
    ),
    passeMatch(
      'p2',
      rival: const ['Bruno', 'Dudu'],
      number: 8,
      round: 2,
      status: 'Completed',
      at: now.subtract(const Duration(minutes: 110)),
      startedAt: now.subtract(const Duration(minutes: 108)),
      endedAt: now.subtract(const Duration(minutes: 60)),
      sets: const [(21, 15), (18, 21), (10, 15)],
      won: false,
    ),
  ];
}

Widget passeApp(
  List<TournamentMatchCardViewModel> cards, {
  TournamentDetail? tournament,
  List<TournamentAnnouncement> notices = const [],
  double textScale = 1,
  bool disableAnimations = true,
  ThemeData? theme,
  Stream<List<TournamentMatchCardViewModel>>? cardsStream,
  String? focusedCategoryId,
  Map<String, String> teamIds = const {'cat': myTeam},
}) => ProviderScope(
  overrides: [
    // A escolhida no cabeçalho; sem isto o Focus segue a da próxima partida.
    if (focusedCategoryId != null)
      focusCategoryIdProvider('t1').overrideWith((ref) => focusedCategoryId),
    tournamentDetailProvider(
      't1',
    ).overrideWith((ref) => Stream.value(tournament ?? passeTournament())),
    tournamentMatchCardsProvider(
      't1',
    ).overrideWith((ref) => cardsStream ?? Stream.value(cards)),
    tournamentUserTeamIdsByCategoryProvider(
      't1',
    ).overrideWith((ref) => Stream.value(teamIds)),
    tournamentAnnouncementsProvider(
      't1',
    ).overrideWith((ref) => Stream.value(notices)),
    myTournamentPredictionEntryProvider('t1').overrideWith((ref) async => null),
  ],
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: theme ?? AppTheme.light,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
        disableAnimations: disableAnimations,
      ),
      child: child!,
    ),
    home: const FocusShellPage(tournamentId: 't1'),
  ),
);

/// Monta a casca num celular e passa a soleira. Sem `pumpAndSettle`: o relógio
/// do passe e o halo não param nunca.
Future<void> pumpPasse(
  WidgetTester tester,
  Widget app, {
  Size size = const Size(390, 844),
  double pixelRatio = 1,
}) async {
  tester.view.physicalSize = size * pixelRatio;
  tester.view.devicePixelRatio = pixelRatio;
  final inset = FakeViewPadding(top: 47 * pixelRatio, bottom: 34 * pixelRatio);
  tester.view.padding = inset;
  tester.view.viewPadding = inset;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
  await tester.pump(const Duration(milliseconds: 700));
}
