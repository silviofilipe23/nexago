import 'package:nexago_app/features/tournaments/data/tournament_match_mapper.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_set.dart';

import 'focus_passe_fixtures.dart';

/// Chaves como `category-bracket-builders.ts` as grava: vaga de grupo com
/// "1º Grupo A", slot à espera com "Vencedor Jogo #N", avanço explícito, e a
/// disputa de 3º lugar no mesmo `round` da final.

const chaveDuos = <String, List<String>>{
  myTeam: ['Lucas', 'Caio'],
  't-pedro': ['Pedro', 'Iago'],
  't-vini': ['Vini', 'Otto'],
  't-bruno': ['Bruno', 'Dudu'],
  't-gabriel': ['Gabriel', 'Renan'],
  't-marcos': ['Marcos', 'Tito'],
  't-zeca': ['Zeca', 'Fred'],
  't-igor': ['Igor', 'Nando'],
};

TournamentMatchCardViewModel chaveMatch(
  int number, {
  String type = 'knockout',
  int round = 1,
  String poolId = '',
  String a = '',
  String b = '',
  String? slotA,
  String? slotB,
  int? winnerTo,
  String? winnerSlot,
  int? loserTo,
  String? loserSlot,
  DateTime? at,
  String? court,
  String? winner,
  String status = 'Scheduled',
  List<(int, int)> sets = const [],
  Map<String, List<String>> duos = chaveDuos,
}) => TournamentMatchCardViewModel(
  match: TournamentMatch(
    id: 'j$number',
    tournamentId: 't1',
    categoryId: 'cat',
    round: round,
    matchType: poolId.isEmpty ? type : 'Group',
    poolId: poolId,
    teamAId: a,
    teamBId: b,
    status: winner == null ? status : 'Completed',
    resultA: '',
    resultB: '',
    isGroupMatch: poolId.isNotEmpty,
    matchNumber: number,
    teamADescription: slotA,
    teamBDescription: slotB,
    winnerId: winner,
    scheduleTime: at?.toUtc(),
    courtName: court,
    winnerAdvanceMatchNumber: winnerTo,
    winnerAdvanceSlot: winnerSlot,
    loserAdvanceMatchNumber: loserTo,
    loserAdvanceSlot: loserSlot,
    sets: [for (final s in sets) TournamentMatchSet(a: s.$1, b: s.$2)],
  ),
  teamA: duo(duos[a] ?? const []),
  teamB: duo(duos[b] ?? const []),
);

DateTime hojeAs(int hour, [int minute = 0]) {
  // Horário de parede do evento (São Paulo, UTC-3), qualquer que seja o fuso da
  // máquina que roda o teste.
  final now = DateTime.now().toUtc().subtract(const Duration(hours: 3));
  return DateTime.utc(now.year, now.month, now.day, hour + 3, minute);
}

/// Oito duplas a partir das quartas. [quarters], [semis] e [finalWinner] são os
/// vencedores já decididos.
List<TournamentMatchCardViewModel> chaveSimples({
  List<String?> quarters = const [null, null, null, null],
  List<String?> semis = const [null, null],
  String? finalWinner,
  String? thirdWinner,
  bool seated = true,
  bool wired = true,
  Map<String, List<String>> duos = chaveDuos,
}) {
  const seeds = [
    ('t-pedro', '1º Grupo A', 't-vini', '2º Grupo D'),
    ('t-bruno', '1º Grupo B', 't-gabriel', '2º Grupo A'),
    ('t-marcos', '1º Grupo C', myTeam, '2º Grupo B'),
    ('t-zeca', '1º Grupo D', 't-igor', '2º Grupo C'),
  ];
  String loserOf(int i) =>
      seeds[i].$1 == quarters[i] ? seeds[i].$3 : seeds[i].$1;
  String semiLoser(int i) {
    final [a, b] = [quarters[2 * i]!, quarters[2 * i + 1]!];
    return semis[i] == a ? b : a;
  }

  List<(int, int)> score(String? winner, String a) => winner == null
      ? const []
      : winner == a
      ? const [(21, 15), (21, 18)]
      : const [(15, 21), (18, 21)];
  assert(seated || loserOf(0).isNotEmpty);

  return [
    for (var i = 0; i < 4; i++)
      chaveMatch(
        25 + i,
        round: 1,
        a: seated ? seeds[i].$1 : '',
        b: seated ? seeds[i].$3 : '',
        slotA: seeds[i].$2,
        slotB: seeds[i].$4,
        winner: quarters[i],
        sets: score(quarters[i], seeds[i].$1),
        winnerTo: wired ? 29 + i ~/ 2 : null,
        winnerSlot: wired ? (i.isEven ? 'A' : 'B') : null,
        at: i == 2 ? hojeAs(15, 30) : hojeAs(14),
        court: i == 2 ? 'Quadra 1' : 'Quadra 2',
        duos: duos,
      ),
    for (var i = 0; i < 2; i++)
      chaveMatch(
        29 + i,
        round: 2,
        a: quarters[2 * i] ?? '',
        b: quarters[2 * i + 1] ?? '',
        slotA: 'Vencedor Jogo #${25 + 2 * i}',
        slotB: 'Vencedor Jogo #${26 + 2 * i}',
        winner: semis[i],
        sets: score(semis[i], quarters[2 * i] ?? ''),
        winnerTo: wired ? 31 : null,
        winnerSlot: wired ? (i == 0 ? 'A' : 'B') : null,
        loserTo: wired ? 32 : null,
        loserSlot: wired ? (i == 0 ? 'A' : 'B') : null,
        at: hojeAs(17),
        duos: duos,
      ),
    chaveMatch(
      31,
      type: 'Final',
      round: 3,
      a: semis[0] ?? '',
      b: semis[1] ?? '',
      slotA: 'Vencedor Jogo #29',
      slotB: 'Vencedor Jogo #30',
      winner: finalWinner,
      sets: score(finalWinner, semis[0] ?? ''),
      at: hojeAs(19),
      court: 'Quadra Central',
      duos: duos,
    ),
    chaveMatch(
      32,
      type: 'Third Place',
      round: 3,
      a: semis[0] == null ? '' : semiLoser(0),
      b: semis[1] == null ? '' : semiLoser(1),
      slotA: 'Perdedor Jogo #29',
      slotB: 'Perdedor Jogo #30',
      winner: thirdWinner,
      sets: score(thirdWinner, semis[0] == null ? '' : semiLoser(0)),
      at: hojeAs(18, 30),
      court: 'Quadra 1',
      duos: duos,
    ),
  ];
}

/// Seis duplas: o atleta e outra folgam na primeira rodada. Como o gerador
/// grava: o bye é partida de verdade, `Scheduled` para sempre, e a dupla já
/// aparece na semifinal.
List<TournamentMatchCardViewModel> chaveComBye() => [
  chaveMatch(1, a: myTeam, winnerTo: 5, winnerSlot: 'A'),
  chaveMatch(2, a: 't-vini', b: 't-bruno', winnerTo: 5, winnerSlot: 'B'),
  chaveMatch(3, a: 't-pedro', winnerTo: 6, winnerSlot: 'A'),
  chaveMatch(4, a: 't-zeca', b: 't-igor', winnerTo: 6, winnerSlot: 'B'),
  chaveMatch(
    5,
    round: 2,
    a: myTeam,
    slotB: 'Vencedor Jogo #2',
    winnerTo: 7,
    winnerSlot: 'A',
    loserTo: 8,
    loserSlot: 'A',
    at: hojeAs(17),
  ),
  chaveMatch(
    6,
    round: 2,
    a: 't-pedro',
    slotB: 'Vencedor Jogo #4',
    winnerTo: 7,
    winnerSlot: 'B',
    loserTo: 8,
    loserSlot: 'B',
  ),
  chaveMatch(7, type: 'Final', round: 3, at: hojeAs(19)),
  chaveMatch(8, type: 'Third Place', round: 3),
];

/// Dupla eliminação de 4 duplas. O atleta joga a WB1; [lostFirst] o manda para
/// a repescagem.
List<TournamentMatchCardViewModel> chaveDupla({bool lostFirst = false}) => [
  chaveMatch(
    1,
    type: 'WB',
    a: myTeam,
    b: 't-pedro',
    winner: lostFirst ? 't-pedro' : null,
    sets: lostFirst ? const [(18, 21), (15, 21)] : const [],
    winnerTo: 4,
    winnerSlot: 'A',
    loserTo: 3,
    loserSlot: 'A',
    at: hojeAs(10),
    court: '1',
  ),
  chaveMatch(
    2,
    type: 'WB',
    a: 't-bruno',
    b: 't-gabriel',
    winner: lostFirst ? 't-bruno' : null,
    sets: lostFirst ? const [(21, 18), (21, 15)] : const [],
    winnerTo: 4,
    winnerSlot: 'B',
    loserTo: 3,
    loserSlot: 'B',
    at: hojeAs(10),
    court: '2',
  ),
  chaveMatch(
    3,
    type: 'LB',
    a: lostFirst ? myTeam : '',
    b: lostFirst ? 't-gabriel' : '',
    slotA: 'Perdedor Jogo #1',
    slotB: 'Perdedor Jogo #2',
    winnerTo: 6,
    winnerSlot: 'B',
    loserTo: 5,
    loserSlot: 'B',
    at: hojeAs(12),
    court: '3',
  ),
  chaveMatch(
    4,
    type: 'WB',
    round: 2,
    a: lostFirst ? 't-pedro' : '',
    b: lostFirst ? 't-bruno' : '',
    slotA: 'Vencedor Jogo #1',
    slotB: 'Vencedor Jogo #2',
    winnerTo: 6,
    winnerSlot: 'A',
    loserTo: 5,
    loserSlot: 'A',
    at: hojeAs(12),
  ),
  chaveMatch(
    5,
    type: 'Third Place',
    slotA: 'Perdedor Jogo #4',
    slotB: 'Perdedor Jogo #3',
  ),
  chaveMatch(
    6,
    type: 'Final',
    slotA: 'Vencedor Jogo #4',
    slotB: 'Vencedor Jogo #3',
    at: hojeAs(16),
    court: 'Quadra Central',
  ),
];

/// Jogos do grupo B do atleta; [open] deixa o último por jogar.
List<TournamentMatchCardViewModel> chaveGrupo({bool open = false}) => [
  chaveMatch(
    1,
    poolId: 'B',
    a: myTeam,
    b: 't-igor',
    winner: myTeam,
    sets: const [(21, 15), (21, 18)],
    at: hojeAs(9),
  ),
  chaveMatch(
    2,
    poolId: 'B',
    round: 2,
    a: myTeam,
    b: 't-bruno',
    winner: 't-bruno',
    sets: const [(18, 21), (15, 21)],
    at: hojeAs(10),
  ),
  chaveMatch(
    3,
    poolId: 'B',
    round: 3,
    a: 't-vini',
    b: myTeam,
    winner: open ? null : myTeam,
    sets: open ? const [] : const [(15, 21), (18, 21)],
    at: hojeAs(12),
    court: '4',
  ),
];

/// Jogo de grupo como o gerador grava: `round` 0 sempre. [winner] encerra.
TournamentMatchCardViewModel chaveJogoDeGrupo(
  int number,
  String pool,
  String a,
  String b, {
  String? winner,
}) => chaveMatch(
  number,
  round: 0,
  poolId: pool,
  a: a,
  b: b,
  winner: winner,
  sets: winner == null
      ? const []
      : winner == a
      ? const [(21, 15), (21, 18)]
      : const [(15, 21), (18, 21)],
  court: '4',
  at: hojeAs(9 + number % 6),
);

/// Dois grupos de três, passam dois. O atleta está no B e termina em
/// [myPlace]; [myOpen] deixa um jogo dele por jogar, e [othersOpen], um do A.
/// As vagas do mata-mata só são preenchidas com os dois grupos completos.
List<TournamentMatchCardViewModel> chaveDoisGrupos({
  int myPlace = 1,
  bool myOpen = false,
  bool othersOpen = true,
}) => [
  chaveJogoDeGrupo(1, 'A', 't-pedro', 't-vini', winner: 't-pedro'),
  chaveJogoDeGrupo(2, 'A', 't-pedro', 't-gabriel', winner: 't-pedro'),
  chaveJogoDeGrupo(
    3,
    'A',
    't-vini',
    't-gabriel',
    winner: othersOpen ? null : 't-vini',
  ),
  chaveJogoDeGrupo(
    4,
    'B',
    myTeam,
    't-bruno',
    winner: myPlace == 1 ? myTeam : 't-bruno',
  ),
  chaveJogoDeGrupo(5, 'B', 't-bruno', 't-igor', winner: 't-bruno'),
  chaveJogoDeGrupo(
    6,
    'B',
    myTeam,
    't-igor',
    winner: myOpen
        ? null
        : myPlace == 3
        ? 't-igor'
        : myTeam,
  ),
  chaveMatch(
    7,
    slotA: '1º Grupo A',
    slotB: '2º Grupo B',
    winnerTo: 9,
    winnerSlot: 'A',
    loserTo: 10,
    loserSlot: 'A',
    at: hojeAs(16),
    court: '1',
  ),
  chaveMatch(
    8,
    slotA: '1º Grupo B',
    slotB: '2º Grupo A',
    winnerTo: 9,
    winnerSlot: 'B',
    loserTo: 10,
    loserSlot: 'B',
    at: hojeAs(17),
    court: '2',
  ),
  chaveMatch(9, type: 'Final', round: 2, at: hojeAs(19)),
  chaveMatch(10, type: 'Third Place', round: 2, at: hojeAs(18)),
];

/// "Todos contra todos" (`buildRoundRobinMatches`): um grupo só e, em cima
/// dele, a final (1º × 2º) e, com quatro ou mais, a disputa de 3º (3º × 4º).
///
/// [order] é a classificação final; [open] deixa por jogar o último jogo, entre
/// o 1º e o 2º. [filled] é depois de o servidor preencher as vagas.
List<TournamentMatchCardViewModel> chaveTodosContraTodos({
  required List<String> order,
  bool open = false,
  bool filled = false,
}) {
  var number = 1;
  final games = [
    for (var i = order.length - 2; i >= 0; i--)
      for (var j = order.length - 1; j > i; j--)
        chaveJogoDeGrupo(
          number++,
          'A',
          order[i],
          order[j],
          winner: open && i == 0 && j == 1 ? null : order[i],
        ),
  ];
  String at(int place) => filled ? order[place - 1] : '';
  return [
    ...games,
    chaveMatch(
      number,
      type: 'Final',
      a: at(1),
      b: at(2),
      slotA: '1º Grupo A',
      slotB: '2º Grupo A',
      at: hojeAs(19),
      court: 'Quadra Central',
    ),
    if (order.length >= 4)
      chaveMatch(
        number + 1,
        type: 'Third Place',
        a: at(3),
        b: at(4),
        slotA: '3º Grupo A',
        slotB: '4º Grupo A',
        at: hojeAs(18),
        court: '3',
      ),
  ];
}

/// Três grupos de dois classificados: seis vagas numa chave de oito, então as
/// duas melhores campanhas folgam (`rankedQualifierEntrants`). O grupo B do
/// atleta ainda joga.
List<TournamentMatchCardViewModel> chaveDeGruposComBye() => [
  chaveJogoDeGrupo(1, 'A', 't-pedro', 't-vini', winner: 't-pedro'),
  chaveJogoDeGrupo(2, 'B', myTeam, 't-bruno'),
  chaveJogoDeGrupo(3, 'C', 't-marcos', 't-zeca'),
  chaveMatch(4, slotA: '1º · melhor campanha', winnerTo: 8, winnerSlot: 'A'),
  chaveMatch(
    5,
    slotA: '2º · melhor campanha',
    slotB: '2º · 2ª melhor campanha',
    winnerTo: 8,
    winnerSlot: 'B',
  ),
  chaveMatch(6, slotA: '1º · 2ª melhor campanha', winnerTo: 9, winnerSlot: 'A'),
  chaveMatch(
    7,
    slotA: '1º · 3ª melhor campanha',
    slotB: '2º · 3ª melhor campanha',
    winnerTo: 9,
    winnerSlot: 'B',
  ),
  chaveMatch(
    8,
    round: 2,
    slotA: '1º · melhor campanha',
    winnerTo: 10,
    winnerSlot: 'A',
  ),
  chaveMatch(
    9,
    round: 2,
    slotA: '1º · 2ª melhor campanha',
    winnerTo: 10,
    winnerSlot: 'B',
  ),
  chaveMatch(10, type: 'Final', round: 3, at: hojeAs(19)),
  chaveMatch(11, type: 'Third Place', round: 3),
];

/// Final de beach tennis decidida no super tie-break, lida pelo mapper: o set
/// decisivo é gravado 1×0, com os pontos em `tb`, e a partida leva o perfil
/// carimbado pelo servidor.
List<TournamentMatchCardViewModel> chaveSuperTiebreak() => [
  TournamentMatchCardViewModel(
    match: TournamentMatchMapper.fromMap('j1', {
      'tournamentId': 't1',
      'categoryId': 'cat',
      'round': 1,
      'matchType': 'Final',
      'poolId': '',
      'isGroupMatch': false,
      'matchNumber': 1,
      'teamAId': 't-pedro',
      'teamBId': myTeam,
      'status': 'Completed',
      'winnerId': myTeam,
      'bestOf': 3,
      'scoringProfile': {
        'kind': 'sets_games',
        'bestOf': 3,
        'gamesPerSet': 6,
        'winByGames': 2,
        'tiebreakAtGames': 6,
        'tiebreakTo': 7,
        'noAd': true,
        'decidingSet': 'super_tiebreak',
        'superTiebreakTo': 10,
      },
      'sets': [
        {'a': 4, 'b': 6},
        {'a': 6, 'b': 3},
        {
          'a': 0,
          'b': 1,
          'tb': {'a': 7, 'b': 10},
        },
      ],
    }),
    teamA: duo(chaveDuos['t-pedro']!),
    teamB: duo(chaveDuos[myTeam]!),
  ),
];
