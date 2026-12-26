import 'package:flutter/painting.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_session.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_source.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_view.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_view_logic.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/ranking/prediction_ranking_board.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/tournament_prediction_entry.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_set.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';

/// O torneio do protótipo aprovado (nomes fictícios): sábado, 15:12, com 14
/// jogos decididos, 2 ao vivo e 4 abertos.

const kDuelViewer = 'bia';
const _scheduled = TournamentMatchStatus.scheduled;
const kDuelLive = TournamentMatchStatus.inProgress;
const kDuelDone = TournamentMatchStatus.completed;

const _categoryNames = {
  'fem': 'Feminino Iniciante',
  'masc': 'Masculino Intermediário',
  'misto': 'Misto Livre',
};

/// "15:40" em São Paulo (UTC-3), gravado como instante UTC.
DateTime at(String time, {int day = 13}) {
  final [hour, minute] = time.split(':').map(int.parse).toList();
  return DateTime.utc(2027, 3, day, hour + 3, minute);
}

TournamentMatchCardTeamViewModel duelTeam(String names, {String? displayName}) {
  final people = names.split(' ');
  return TournamentMatchCardTeamViewModel(
    displayName: displayName ?? people.map((n) => '$n Silva').join(' / '),
    rosterSize: people.length,
    rosterNames: [for (final name in people) '$name Silva'],
    // Como o app: a equipe grande só traz os dois primeiros com foto.
    players: [
      for (final name in people.take(2))
        TournamentMatchCardPlayerViewModel(
          initials: '${name[0]}S',
          avatarColor: const Color(0xFF000000),
          avatarUrl: 'https://foto/$name',
          name: '$name Silva',
        ),
    ],
  );
}

/// Os lados de [id] são "[id]-A" e "[id]-B"; [sets] vai como "21-18 14-11".
TournamentMatchCardViewModel duelCard(
  String id, {
  String a = 'Lu Pri',
  String b = 'Nina Carol',
  String category = 'fem',
  String type = 'group',
  String pool = '',
  String? time = '15:40',
  int day = 13,
  String? court = '1',
  String courtId = '',
  String status = _scheduled,
  String? winner,
  String sets = '',
  int number = 1,
  bool hasSides = true,
  TournamentMatchCardTeamViewModel? teamA,
}) => TournamentMatchCardViewModel(
  match: TournamentMatch(
    id: id,
    tournamentId: 't1',
    categoryId: category,
    round: 1,
    matchType: type,
    poolId: pool,
    teamAId: hasSides ? '$id-A' : '',
    teamBId: hasSides ? '$id-B' : '',
    status: status,
    resultA: '',
    resultB: '',
    isGroupMatch: type == 'group',
    matchNumber: number,
    courtName: court,
    courtId: courtId,
    scheduleTime: time == null ? null : at(time, day: day),
    winnerId: winner == null ? null : '$id-$winner',
    sets: [
      for (final set in sets.split(' ').where((s) => s.isNotEmpty))
        TournamentMatchSet(
          a: int.parse(set.split('-').first),
          b: int.parse(set.split('-').last),
        ),
    ],
  ),
  teamA: teamA ?? duelTeam(a),
  teamB: duelTeam(b),
);

const _semi = 'Semi-Final';
const _quarter = 'Quarter-Final';

TournamentMatchCardViewModel _done(
  int number,
  String category,
  String type,
  String court,
  String time,
  String a,
  String b,
  String winner,
  String sets,
) => duelCard(
  _id(number),
  number: number,
  category: category,
  type: type.length == 1 ? 'group' : type,
  pool: type.length == 1 ? type : '',
  court: court,
  time: time,
  a: a,
  b: b,
  status: kDuelDone,
  winner: winner,
  sets: sets,
);

String _id(int number) => 'j${'$number'.padLeft(2, '0')}';

final List<TournamentMatchCardViewModel> duelCards = [
  _done(1, 'fem', 'A', '1', '09:00', 'Nina Carol', 'Duda Jô', 'B', '17-21'),
  _done(2, 'fem', 'B', '2', '09:00', 'Tati Mel', 'Rê Gabi', 'B', '19-21'),
  _done(3, 'masc', 'A', '1', '09:40', 'Caio Juca', 'Léo Tom', 'A', '21-14'),
  _done(4, 'masc', 'B', '2', '09:40', 'Davi Ravi', 'Igor Beto', 'A', '21-18'),
  _done(5, 'misto', 'A', '1', '10:20', 'Lia Gui', 'Bel Edu', 'B', '16-21'),
  _done(6, 'misto', 'B', '2', '10:20', 'Malu Zé', 'Isa Théo', 'B', '20-22'),
  _done(7, 'fem', 'A', '1', '11:00', 'Duda Jô', 'Sol Vivi', 'B', '15-21'),
  _done(8, 'masc', 'A', '2', '11:00', 'Caio Juca', 'Hugo Alê', 'A', '21-19'),
  _done(9, 'misto', 'A', '1', '11:40', 'Lia Gui', 'Cris Dudu', 'A', '21-12'),
  _done(
    10,
    'fem',
    _quarter,
    '1',
    '12:20',
    'Tati Mel',
    'Duda Jô',
    'A',
    '21-16 21-18',
  ),
  _done(
    11,
    'fem',
    _quarter,
    '2',
    '12:20',
    'Nina Carol',
    'Rê Gabi',
    'A',
    '18-21 21-17 15-11',
  ),
  _done(
    12,
    'masc',
    _quarter,
    '1',
    '13:00',
    'Igor Beto',
    'Léo Tom',
    'B',
    '17-21 19-21',
  ),
  _done(
    13,
    'misto',
    _semi,
    '2',
    '13:00',
    'Malu Zé',
    'Bel Edu',
    'A',
    '21-19 18-21 15-13',
  ),
  _done(
    14,
    'misto',
    _semi,
    '1',
    '13:40',
    'Lia Gui',
    'Isa Théo',
    'B',
    '14-21 18-21',
  ),
  duelCard(
    'j15',
    number: 15,
    category: 'masc',
    type: _quarter,
    court: '1',
    time: '14:40',
    a: 'Hugo Alê',
    b: 'Maximiliano Wellington',
    status: kDuelLive,
    sets: '21-18 14-11',
  ),
  duelCard(
    'j16',
    number: 16,
    category: 'masc',
    type: _quarter,
    court: '2',
    time: '14:40',
    a: 'Davi Ravi',
    b: 'Pedro Samuca',
    status: kDuelLive,
    sets: '21-15 16-13',
  ),
  duelCard(
    'j17',
    number: 17,
    type: _semi,
    court: '1',
    time: '15:40',
    a: 'Sol Vivi',
    b: 'Tati Mel',
  ),
  duelCard(
    'j18',
    number: 18,
    type: _semi,
    court: '2',
    time: '15:40',
    a: 'Lu Pri',
    b: 'Nina Carol',
  ),
  duelCard(
    'j19',
    number: 19,
    category: 'masc',
    type: _semi,
    court: '1',
    time: '16:20',
    a: 'Caio Juca',
    b: 'Léo Tom',
  ),
  duelCard(
    'j20',
    number: 20,
    category: 'misto',
    type: 'Final',
    court: 'Quadra Central',
    time: '17:00',
    a: 'Malu Zé',
    b: 'Isa Théo',
  ),
];

/// Um caractere por jogo: 'A', 'B' ou '-' (sem palpite).
Map<String, String> duelPicks(String sides) => {
  for (final (index, side) in sides.split('').indexed)
    if (side != '-') _id(index + 1): '${_id(index + 1)}-$side',
};

final Map<String, String> biaPicks = duelPicks('ABABABBAA-ABBBABB-A-');

/// Quantos foram em cada lado, com a Bia na conta.
const _crowds = [
  (11, 20), (12, 22), (15, 17), (15, 17), (12, 20), (13, 22), (12, 21), //
  (19, 12), (17, 17), (15, 11), (18, 14), (8, 24), (19, 13), (16, 16),
  (14, 12), (16, 8),
];

const _people = 38;
const _ahead = 6;

/// 38 pessoas, com a Bia em 7º. [openPicks] é o palpite de todos os outros em
/// jogo aberto: nunca pode chegar à tela.
List<TournamentPredictionEntry> duelEntries({String openPicks = 'A'}) {
  Map<String, String> picksOfPerson(int person) => {
    for (final (index, (inA, inB)) in _crowds.indexed)
      if (_sideOfPerson(index, person, inA, inB) case final side?)
        _id(index + 1): '${_id(index + 1)}-$side',
    for (var number = 17; number <= 20; number++)
      _id(number): '${_id(number)}-$openPicks',
  };
  return [
    TournamentPredictionEntry(userId: kDuelViewer, score: 9, picks: biaPicks),
    for (var person = 0; person < _people - 1; person++)
      TournamentPredictionEntry(
        userId: 'p$person',
        score: person < _ahead ? 12 : 3,
        picks: picksOfPerson(person),
      ),
  ];
}

String? _sideOfPerson(int index, int person, int inA, int inB) {
  final bia = biaPicks[_id(index + 1)] ?? '';
  final othersInA = inA - (bia.endsWith('A') ? 1 : 0);
  final othersInB = inB - (bia.endsWith('B') ? 1 : 0);
  if (person < othersInA) return 'A';
  return person < othersInA + othersInB ? 'B' : null;
}

TournamentDetail duelTournament() => TournamentDetail(
  id: 't1',
  name: 'Open de Verão Areia Viva',
  location: '',
  city: '',
  dateLabel: '',
  startDate: DateTime(2027, 3, 13),
  endDate: null,
  categories: const [],
  format: TournamentFormat.dupla,
  priceLabel: '',
  priceValue: 0,
  spotsLeft: 0,
  spotsTotal: 0,
  status: TournamentListingStatus.open,
  featured: false,
  enrolledCount: 0,
  liveMatchesNow: 0,
  sport: 'beachVolleyball',
  categoryOffers: [
    for (final MapEntry(:key, :value) in _categoryNames.entries)
      TournamentCategoryOffer(id: key, name: value, entryFee: 0),
  ],
);

/// [entries] nulo: o ranking não carregou.
PredictionDuelSource duelSource(
  List<TournamentMatchCardViewModel> cards, {
  List<TournamentPredictionEntry>? entries,
  bool hasTournament = true,
  String viewerId = kDuelViewer,
}) => PredictionDuelSource(
  allCards: cards,
  tournament: hasTournament ? duelTournament() : null,
  viewerId: viewerId,
  board: entries == null
      ? null
      : buildPredictionRankingBoard(
          entries: entries,
          cards: cards,
          viewerId: viewerId,
        ),
);

PredictionDuelSource biaSource({String openPicks = 'A'}) =>
    duelSource(duelCards, entries: duelEntries(openPicks: openPicks));

PredictionDuelView duelView(
  PredictionDuelSource source, [
  Map<String, String> picks = const {},
  PredictionDuelSession? session,
]) => buildPredictionDuelView(
  source: source,
  picks: picks,
  session: session ?? PredictionDuelSession.start(source, picks),
);

List<String> idsOf(PredictionDuelView view) => [
  for (final game in view.games) game.matchId,
];

List<TournamentMatchCardViewModel> replacing(
  List<TournamentMatchCardViewModel> cards,
  TournamentMatchCardViewModel changed,
) => [
  for (final card in cards) card.match.id == changed.match.id ? changed : card,
];

/// Todo texto e número do palco, da lista e do resumo, para comparar vistas.
String everythingIn(PredictionDuelView view) => [
  '${view.header.title} ${view.header.scopeLabel}',
  for (final s in view.segments)
    '${s.matchId} ${s.fill} ${s.tone} ${s.semanticLabel}',
  for (final g in view.games) ...[
    '${g.matchId} ${g.phaseLabel} ${g.whereLabel} ${g.pick} ${g.points}',
    g.semanticLabel,
    for (final t in [g.sideA, g.sideB])
      '${t.name} ${t.points} ${t.setsLabel} ${t.semanticLabel}',
  ],
  '${view.footer.title} ${view.footer.subtitle}',
  '${view.footer.undoLabel} ${view.footer.finishLabel}',
  for (final group in view.queueList.groups)
    for (final g in group.games)
      '${group.label} ${g.semanticLabel} ${g.statusLabel} ${g.phaseLabel}',
  for (final w in view.results.waiting) '${w.pickedName} ${w.subtitle}',
  for (final l in view.results.live)
    '${l.standingLabel} ${l.myScore} ${l.crowd?.label} '
        '${l.crowd?.sideA}-${l.crowd?.sideB}',
  for (final c in view.results.checked) '${c.resultLine} ${c.detailLine}',
  '${view.results.noteTitle} ${view.results.noteBody}',
].join('\n');
