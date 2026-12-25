import 'package:nexago_app/core/time/nexago_event_timezone.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_logic.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_live_score.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_set.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';

/// As três cenas do protótipo (torneio inventado, sábado 13/03 e domingo
/// 14/03 de 2027), com os view models de verdade.

const saturday = 13;
const sunday = 14;
const monday = 15;

const _gameLength = Duration(minutes: 30);

/// Dia de março de 2027 e "HH:mm" na parede de São Paulo, como instante UTC.
DateTime at(int day, String time) {
  final [hour, minute] = time.split(':').map(int.parse).toList();
  return nexagoEventDateTime(
    year: 2027,
    month: 3,
    day: day,
    hour: hour,
    minute: minute,
  );
}

const rosters = <String, List<String>>{
  'bia': ['Bia', 'Lu'],
  'nina': ['Nina', 'Carol'],
  'duda': ['Duda', 'Jô'],
  'sol': ['Sol', 'Vivi'],
  'tati': ['Tati', 'Mel'],
  're': ['Rê', 'Gabi'],
  'malu': ['Malu', 'Isa'],
  'maria': ['Maria Eduarda', 'Ana Carolina'],
};

const biaTeams = {'bia'};
const visitor = <String>{};

final saturdayNow = at(saturday, '15:12');
final openingNow = at(saturday, '08:40');
final decisionNow = at(sunday, '11:24');

TournamentMatchCardTeamViewModel teamOf(String teamId, {String slot = ''}) {
  final roster = rosters[teamId] ?? const <String>[];
  return TournamentMatchCardTeamViewModel(
    displayName: roster.isEmpty ? slot : roster.join(' / '),
    players: const [],
    rosterNames: roster,
  );
}

/// Uma partida. [sets] são os sets do doc, na ótica de A; [winner] é o id.
TournamentMatchCardViewModel card(
  int number, {
  String? id,
  String a = '',
  String b = '',
  String slotA = '',
  String slotB = '',
  String pool = '',
  String type = '',
  String court = 'Quadra 1',
  String status = TournamentMatchStatus.scheduled,
  DateTime? time,
  DateTime? startedAt,
  DateTime? endedAt,
  List<(int, int)> sets = const [],
  String? winner,
  String serving = '',
  String queueStatus = '',
  String resultA = '',
  String resultB = '',
  MatchLiveScore? liveScore,
  int? bestOf,
  int round = 0,
  int? winnerTo,
  TournamentMatchCardTeamViewModel? teamA,
  TournamentMatchCardTeamViewModel? teamB,
}) => TournamentMatchCardViewModel(
  match: TournamentMatch(
    id: id ?? 'j$number',
    tournamentId: 't1',
    categoryId: 'c1',
    round: round,
    winnerAdvanceMatchNumber: winnerTo,
    teamADescription: a.isEmpty && slotA.isNotEmpty ? slotA : null,
    teamBDescription: b.isEmpty && slotB.isNotEmpty ? slotB : null,
    matchType: type.isEmpty ? (pool.isEmpty ? 'Final' : 'Group') : type,
    poolId: pool,
    teamAId: a,
    teamBId: b,
    status: status,
    resultA: resultA,
    resultB: resultB,
    isGroupMatch: pool.isNotEmpty,
    matchNumber: number,
    sets: [for (final (x, y) in sets) TournamentMatchSet(a: x, b: y)],
    winnerId: winner,
    scheduleTime: time,
    matchStartedAt: startedAt,
    matchEndedAt: endedAt,
    courtName: court,
    servingTeamId: serving,
    queueStatus: queueStatus,
    liveScore: liveScore,
    bestOf: bestOf ?? (pool.isEmpty ? 3 : 1),
  ),
  teamA: teamA ?? teamOf(a, slot: slotA),
  teamB: teamB ?? teamOf(b, slot: slotB),
);

TournamentMatchCardViewModel done(
  int number,
  DateTime time,
  String a,
  String b,
  List<(int, int)> sets, {
  String pool = '',
  String type = '',
  String court = 'Quadra 1',
}) {
  final won = sets.where((s) => s.$1 > s.$2).length;
  return card(
    number,
    a: a,
    b: b,
    pool: pool,
    type: type,
    court: court,
    time: time,
    startedAt: time,
    endedAt: time.add(_gameLength),
    status: TournamentMatchStatus.completed,
    sets: sets,
    winner: won * 2 > sets.length ? a : b,
  );
}

typedef _Group = (int, String, String, String, String, String);

/// (número, grupo, hora, quadra, A, B)
const List<_Group> _groupStage = [
  (1, 'A', '09:00', 'Quadra 1', 'bia', 'nina'),
  (2, 'A', '09:00', 'Quadra 2', 'duda', 'sol'),
  (3, 'B', '09:40', 'Quadra 1', 'tati', 're'),
  (4, 'B', '09:40', 'Quadra 2', 'malu', 'maria'),
  (5, 'A', '11:00', 'Quadra 1', 'bia', 'sol'),
  (6, 'A', '11:00', 'Quadra 2', 'nina', 'duda'),
  (7, 'B', '11:40', 'Quadra 1', 'tati', 'malu'),
  (8, 'B', '11:40', 'Quadra 2', 're', 'maria'),
  (9, 'A', '14:40', 'Quadra 1', 'nina', 'sol'),
  (10, 'B', '14:40', 'Quadra 2', 'tati', 'maria'),
  (11, 'A', '15:40', 'Quadra 2', 'bia', 'duda'),
  (12, 'B', '15:40', 'Quadra 1', 're', 'malu'),
];

const Map<int, (int, int)> _scores = {
  1: (21, 16),
  2: (17, 21),
  3: (21, 19),
  4: (18, 21),
  5: (19, 21),
  6: (21, 14),
  7: (21, 12),
  8: (22, 20),
  9: (18, 21),
  10: (23, 21),
  11: (21, 15),
  12: (21, 17),
};

TournamentMatchCardViewModel _groupDone(_Group g) => done(
  g.$1,
  at(saturday, g.$3),
  g.$5,
  g.$6,
  [_scores[g.$1] ?? (0, 0)],
  pool: g.$2,
  court: g.$4,
);

TournamentMatchCardViewModel _groupOpen(_Group g) => card(
  g.$1,
  a: g.$5,
  b: g.$6,
  pool: g.$2,
  court: g.$4,
  time: at(saturday, g.$3),
);

TournamentMatchCardViewModel _groupLive(
  _Group g, {
  required String startedAt,
  required (int, int) points,
  required String serving,
}) => card(
  g.$1,
  a: g.$5,
  b: g.$6,
  pool: g.$2,
  court: g.$4,
  time: at(saturday, g.$3),
  startedAt: at(saturday, startedAt),
  status: TournamentMatchStatus.inProgress,
  sets: [points],
  serving: serving,
);

List<TournamentMatchCardViewModel> _knockoutPending() => [
  card(
    13,
    type: 'Semi-Final',
    court: 'Quadra Central',
    time: at(sunday, '09:00'),
    slotA: '1º do Grupo A',
    slotB: '2º do Grupo B',
  ),
  card(
    14,
    type: 'Semi-Final',
    time: at(sunday, '09:00'),
    slotA: '1º do Grupo B',
    slotB: '2º do Grupo A',
  ),
  card(
    15,
    type: 'Third Place',
    time: at(sunday, '10:20'),
    slotA: 'Perdedor do jogo 13',
    slotB: 'Perdedor do jogo 14',
  ),
  card(
    16,
    court: 'Quadra Central',
    time: at(sunday, '11:00'),
    slotA: 'Vencedor do jogo 13',
    slotB: 'Vencedor do jogo 14',
  ),
];

/// Sábado, 15:12: 8 encerrados, 2 ao vivo, 2 agendados, 4 a definir.
List<TournamentMatchCardViewModel> saturdayCards() => [
  for (final g in _groupStage.take(8)) _groupDone(g),
  _groupLive(
    _groupStage[8],
    startedAt: '14:52',
    points: (14, 11),
    serving: 'nina',
  ),
  _groupLive(
    _groupStage[9],
    startedAt: '14:55',
    points: (16, 18),
    serving: 'maria',
  ),
  for (final g in _groupStage.skip(10)) _groupOpen(g),
  ..._knockoutPending(),
];

/// Sábado, 08:40: nada começou.
List<TournamentMatchCardViewModel> openingCards() => [
  for (final g in _groupStage) _groupOpen(g),
  ..._knockoutPending(),
];

TournamentMatchCardViewModel liveFinal() => card(
  16,
  a: 'sol',
  b: 'bia',
  court: 'Quadra Central',
  time: at(sunday, '11:00'),
  startedAt: at(sunday, '11:06'),
  status: TournamentMatchStatus.inProgress,
  sets: const [(21, 19), (12, 14)],
  serving: 'bia',
);

/// Domingo, 11:24: 15 encerrados e a final ao vivo, no 2º set.
List<TournamentMatchCardViewModel> decisionCards() => [
  for (final g in _groupStage) _groupDone(g),
  done(
    13,
    at(sunday, '09:00'),
    'sol',
    're',
    const [(21, 18), (17, 21), (15, 12)],
    type: 'Semi-Final',
    court: 'Quadra Central',
  ),
  done(14, at(sunday, '09:00'), 'tati', 'bia', const [
    (21, 19),
    (16, 21),
    (12, 15),
  ], type: 'Semi-Final'),
  done(15, at(sunday, '10:20'), 're', 'tati', const [
    (15, 21),
    (17, 21),
  ], type: 'Third Place'),
  liveFinal(),
];

const openingChances = {'j1': 0.54, 'j3': 0.47, 'j11': 0.58};

CategoryScoreboardView viewOf(
  List<TournamentMatchCardViewModel> cards, {
  Set<String> teams = visitor,
  Set<String> followed = const {},
  Map<String, double> chances = const {},
  DateTime? now,
  String filter = ScoreboardFilterIds.all,
  String? pinned,
}) {
  final view = buildCategoryScoreboardView(
    cards: cards,
    athleteTeamIds: teams,
    followedMatchIds: followed,
    winProbabilityA: chances,
    now: now ?? saturdayNow,
    filterId: filter,
    pinnedMatchId: pinned,
  );
  if (view == null) throw StateError('A cena não tem partidas');
  return view;
}

CategoryScoreboardView saturdayView({
  Set<String> teams = biaTeams,
  String filter = ScoreboardFilterIds.all,
  String? pinned,
}) => viewOf(
  saturdayCards(),
  teams: teams,
  followed: const {'j9'},
  chances: const {'j11': 0.58},
  filter: filter,
  pinned: pinned,
);

CategoryScoreboardView openingView({String filter = ScoreboardFilterIds.all}) =>
    viewOf(
      openingCards(),
      teams: biaTeams,
      chances: openingChances,
      now: openingNow,
      filter: filter,
    );

CategoryScoreboardView decisionView({
  Set<String> teams = visitor,
  String filter = ScoreboardFilterIds.all,
}) => viewOf(
  decisionCards(),
  teams: teams,
  followed: const {'j16'},
  now: decisionNow,
  filter: filter,
);

extension ScoreboardViewReading on CategoryScoreboardView {
  /// "A seguir | horário previsto | 2 | j12": uma linha por seção.
  List<String> get outline => [
    for (final s in sections)
      '${s.title} | ${s.subtitle} | ${s.count} | '
          '${s.rows.map((r) => r.matchId).join(' ')}',
  ];

  List<String> get pageIds => [for (final p in stagePages) p.matchId];

  ScoreboardStagePage page(String id) =>
      stagePages.firstWhere((p) => p.matchId == id);

  ScoreboardRow row(String id) =>
      sections.expand((s) => s.rows).firstWhere((r) => r.matchId == id);
}
