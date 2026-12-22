import 'package:nexago_app/core/sports/scoring_profile.dart';
import 'package:nexago_app/features/ladder/domain/ladder.dart';
import 'package:nexago_app/features/ladder/domain/ladder_group.dart';

/// Atleta logado nos testes (p4 do grupo: é quem marca o jogo).
const String testUid = 'u4';

/// Padel do ranking: set único até 6, tie-break até 7 no 6×6.
const SetsGamesProfile padelProfile = SetsGamesProfile(
  bestOf: 1,
  gamesPerSet: 6,
  winByGames: 2,
  tiebreakAtGames: 6,
  tiebreakTo: 7,
  noAd: true,
  decidingSet: DecidingSet.full,
  superTiebreakTo: 10,
);

/// Perfil como o Firestore grava.
const Map<String, Object?> padelProfileRaw = {
  'kind': 'sets_games',
  'bestOf': 1,
  'gamesPerSet': 6,
  'winByGames': 2,
  'tiebreakAtGames': 6,
  'tiebreakTo': 7,
  'noAd': true,
  'decidingSet': 'full',
  'superTiebreakTo': 10,
};

/// Rodada 3 começa na segunda 01/02/2027 (00:00 em SP = 03:00 UTC).
const String roundStart = '2027-02-01';

DateTime sp(int month, int day, [int hour = 0, int minute = 0]) =>
    DateTime.utc(2027, month, day, hour + 3, minute);

Ladder testLadder({
  LadderStatus status = LadderStatus.running,
  int currentRound = 3,
  Map<String, Object?> extra = const {},
}) =>
    Ladder.fromMap('lad1', {
      'name': 'Ranking Padel 2027',
      'sport': 'padel',
      'status': switch (status) {
        LadderStatus.draft => 'draft',
        LadderStatus.running => 'running',
        LadderStatus.closed => 'closed',
        LadderStatus.cancelled => 'cancelled',
      },
      'seasonYear': 2027,
      'divisions': [
        {
          'id': 'm',
          'label': 'Masculino',
          'categories': ['A', 'B', 'C'],
        },
      ],
      'roundDurationDays': 21,
      'firstRoundStartsOn': '2026-12-07',
      'currentRound': currentRound,
      'scoringProfile': padelProfileRaw,
      ...extra,
    });

Map<String, Object?> athleteMap(String uid, String name, String category) =>
    {'uid': uid, 'name': name, 'photoUrl': null, 'category': category};

/// Grupo de 4 (u1..u4) da rodada 3, com o rodízio do regulamento.
Map<String, Object?> groupMap({
  List<Map<String, Object?>> proposals = const [],
  Map<String, Object?>? fixed,
  List<Map<String, Object?>> walkovers = const [],
  String resultStatus = 'none',
  List<List<Map<String, Object?>>> sets = const [[], [], []],
  List<bool> interrupted = const [false, false, false],
  String? reportedBy,
  DateTime? reportedAt,
  List<String> tiebreak = const [],
  List<String>? manualOrder,
  String status = 'open',
  List<Map<String, Object?>> standings = const [],
}) =>
    {
      'round': 3,
      'divisionId': 'm',
      'index': 2,
      'athleteIds': ['u1', 'u2', 'u3', 'u4'],
      'athletes': [
        athleteMap('u1', 'Ana Souza', 'A'),
        athleteMap('u2', 'Bia Lima', 'A'),
        athleteMap('u3', 'Cris Melo', 'B'),
        athleteMap('u4', 'Duda Reis', 'C'),
      ],
      'responsibleId': 'u4',
      'games': [
        {
          'sideA': ['u1', 'u4'],
          'sideB': ['u2', 'u3'],
          'sitsOut': null,
          'sets': sets[0],
          'interrupted': interrupted[0]
        },
        {
          'sideA': ['u1', 'u2'],
          'sideB': ['u3', 'u4'],
          'sitsOut': null,
          'sets': sets[1],
          'interrupted': interrupted[1]
        },
        {
          'sideA': ['u1', 'u3'],
          'sideB': ['u2', 'u4'],
          'sitsOut': null,
          'sets': sets[2],
          'interrupted': interrupted[2]
        },
      ],
      'proposals': proposals,
      'fixed': fixed,
      'walkovers': walkovers,
      'resultStatus': resultStatus,
      'reportedBy': reportedBy,
      'reportedAt': reportedAt,
      'contestedBy': null,
      'contestReason': '',
      'tiebreak': tiebreak,
      'manualOrder': manualOrder,
      'status': status,
      'standings': standings,
    };

LadderGroup testGroup({
  List<Map<String, Object?>> proposals = const [],
  Map<String, Object?>? fixed,
  List<Map<String, Object?>> walkovers = const [],
  String resultStatus = 'none',
  List<List<Map<String, Object?>>> sets = const [[], [], []],
  List<bool> interrupted = const [false, false, false],
  String? reportedBy,
  DateTime? reportedAt,
  List<String> tiebreak = const [],
  List<String>? manualOrder,
  String status = 'open',
  List<Map<String, Object?>> standings = const [],
}) =>
    LadderGroup.fromMap(
      '3_m_2',
      groupMap(
        proposals: proposals,
        fixed: fixed,
        walkovers: walkovers,
        resultStatus: resultStatus,
        sets: sets,
        interrupted: interrupted,
        reportedBy: reportedBy,
        reportedAt: reportedAt,
        tiebreak: tiebreak,
        manualOrder: manualOrder,
        status: status,
        standings: standings,
      ),
    );

Map<String, Object?> proposal(
  String id,
  String by,
  DateTime startsAt, {
  Map<String, String> answers = const {},
  String place = 'Arena Leste',
}) =>
    {
      'id': id,
      'by': by,
      'startsAt': startsAt,
      'place': place,
      'answers': answers
    };

Map<String, Object?> set(int a, int b, [int? tbA, int? tbB]) => {
      'a': a,
      'b': b,
      if (tbA != null) 'tb': {'a': tbA, 'b': tbB},
    };

/// u1+u4 6×3; u1+u2 6×1; u1+u3 7×6 (7-4): u1 3V, os outros 1V cada.
const List<List<Map<String, Object?>>> playedSets = [
  [
    {'a': 6, 'b': 3}
  ],
  [
    {'a': 6, 'b': 1}
  ],
  [
    {
      'a': 7,
      'b': 6,
      'tb': {'a': 7, 'b': 4},
    },
  ],
];

Map<String, Object?> entryMap({
  required String uid,
  required String name,
  required String category,
  int? position,
  String status = 'active',
  List<Map<String, Object?>> history = const [],
}) =>
    {
      'uid': uid,
      'divisionId': 'm',
      'category': category,
      'status': status,
      'name': name,
      'photoUrl': null,
      'position': position,
      'consecutiveWalkovers': 0,
      'history': history,
    };
