import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_set.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/focus_section.dart';

import 'focus_passe_fixtures.dart';

/// Os grupos da categoria do canvas "Passe", com o atleta no grupo B.

const _names = <String, List<String>>{
  myTeam: ['Lucas', 'Caio'],
  'bd': ['Bruno', 'Dudu'],
  'rl': ['Rafa', 'Leo'],
  'tg': ['Téo', 'Guga'],
};

TournamentDetail grupoTournament({
  int qualifiers = 2,
  int overall = 0,
  int extra = 0,
}) {
  final base = passeTournament();
  return TournamentDetail(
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
    categoryOffers: [
      TournamentCategoryOffer(
        id: 'cat',
        name: 'Masculino C',
        entryFee: 90,
        qualifiersPerGroup: qualifiers,
        overallQualifiers: overall,
        extraQualifiers: extra,
      ),
    ],
  );
}

/// Uma partida entre [a] e [b]; com [sets], já encerrada (salvo [status]).
TournamentMatchCardViewModel groupGame(
  String a,
  String b, {
  required int number,
  int round = 1,
  String pool = 'B',
  List<(int, int)> sets = const [],
  String? status,
  String? court,
  DateTime? at,
  String? descA,
  String? descB,
  String? type,
  int bestOf = 3,
  bool walkover = false,
  Map<String, List<String>> names = const {},
}) {
  final setsA = sets.where((s) => s.$1 > s.$2).length;
  final setsB = sets.where((s) => s.$2 > s.$1).length;
  List<String> of(String id) =>
      names[id] ?? _names[id] ?? (id.isEmpty ? const [] : ['Ana $id', 'Bia']);
  return TournamentMatchCardViewModel(
    match: TournamentMatch(
      id: 'g$number',
      tournamentId: 't1',
      categoryId: 'cat',
      round: round,
      matchType: type ?? (pool.isEmpty ? 'knockout' : 'Group'),
      poolId: pool,
      teamAId: a,
      teamBId: b,
      teamADescription: descA,
      teamBDescription: descB,
      status: status ?? (sets.isEmpty && !walkover ? 'Scheduled' : 'Completed'),
      // Como `walkoverFields` grava: sem sets, vitória do lado A.
      resultA: walkover ? 'W.O.' : '',
      resultB: walkover ? '0' : '',
      isGroupMatch: pool.isNotEmpty,
      matchNumber: number,
      sets: [for (final s in sets) TournamentMatchSet(a: s.$1, b: s.$2)],
      bestOf: bestOf,
      winnerId: walkover
          ? a
          : sets.isEmpty || status != null
          ? null
          : (setsA > setsB ? a : b),
      courtName: court,
      scheduleTime: at?.toUtc(),
      matchEndedAt: sets.isEmpty || status != null
          ? null
          : DateTime.now().toUtc(),
    ),
    teamA: duo(of(a)),
    teamB: duo(of(b)),
  );
}

/// O grupo B do canvas. Com [othersDone], só falta o jogo do atleta; com
/// [mine], nem ele.
List<TournamentMatchCardViewModel> grupoB({
  bool othersDone = true,
  List<(int, int)> mine = const [],
}) => [
  groupGame(myTeam, 'tg', number: 3, sets: const [(21, 13), (21, 16)]),
  groupGame('bd', 'rl', number: 4, sets: const [(21, 17), (21, 14)]),
  groupGame(
    myTeam,
    'bd',
    number: 8,
    round: 2,
    sets: const [(21, 19), (15, 21), (10, 15)],
  ),
  groupGame('rl', 'tg', number: 9, round: 2, sets: const [(21, 18), (21, 14)]),
  groupGame(
    'bd',
    'tg',
    number: 13,
    round: 3,
    sets: othersDone ? const [(21, 16), (21, 18)] : const [],
  ),
  groupGame(
    myTeam,
    'rl',
    number: 14,
    round: 3,
    sets: mine,
    court: 'Quadra 3',
    at: DateTime.now().add(const Duration(minutes: 42)),
  ),
];

/// Um grupo como o gerador grava (`roundRobinRounds(...).flat()` em
/// `category-bracket-builders.ts`): `round: 0` em TODO jogo, a rodada só existe
/// na ordem de `matchNumber`. Em [results], por número de jogo, os sets; em
/// [canceled], os cancelados.
List<TournamentMatchCardViewModel> generatedGroup(
  List<String> teams, {
  String pool = 'B',
  Map<int, List<(int, int)>> results = const {},
  Set<int> canceled = const {},
  int bestOf = 3,
  int from = 0,
  String? court,
}) {
  final order = [...teams, if (teams.length.isOdd) ''];
  final n = order.length;
  final cards = <TournamentMatchCardViewModel>[];
  for (var r = 0; r < n - 1; r++) {
    for (var i = 0; i < n ~/ 2; i++) {
      final (a, b) = (order[i], order[n - 1 - i]);
      if (a.isEmpty || b.isEmpty) continue;
      final number = cards.length + 1;
      final off = canceled.contains(number);
      cards.add(
        groupGame(
          a,
          b,
          number: from + number,
          round: 0,
          type: 'group',
          pool: pool,
          bestOf: bestOf,
          sets: off ? const [] : results[number] ?? const [],
          status: off ? 'Canceled' : null,
          court: court,
        ),
      );
    }
    order.insert(1, order.removeLast());
  }
  return cards;
}

/// "Todos contra todos" de quatro duplas em que perder a última deixa o atleta
/// em 3º: fora da final, mas com a disputa de 3º pela frente.
List<TournamentMatchCardViewModel> allPlayAll({
  List<(int, int)> mine = const [],
}) => [
  ...generatedGroup(
    const ['bd', 'rl', 'tg', myTeam],
    results: {
      1: const [(21, 15), (21, 15)],
      2: const [(15, 21), (15, 21)],
      3: const [(21, 15), (21, 15)],
      4: const [(21, 15), (21, 15)],
      5: const [(21, 15), (21, 15)],
      6: mine,
    },
    court: 'Quadra 3',
  ),
  ...roundRobinFinals(),
];

/// Grupo de 3 com um jogo cancelado: o servidor não fecha a tabela.
List<TournamentMatchCardViewModel> groupWithCanceled({bool mineDone = true}) =>
    generatedGroup(
      const [myTeam, 'rl', 'bd'],
      canceled: const {1},
      results: {
        2: const [(21, 15), (21, 15)],
        if (mineDone) 3: const [(21, 15), (21, 15)],
      },
    );

/// Set único em que vencer por 2 pontos dá o 2º lugar e vencer por W.O., que
/// não soma saldo, deixa o atleta em último.
List<TournamentMatchCardViewModel> walkoverTrap() => generatedGroup(
  const ['bd', 'tg', myTeam, 'rl'],
  bestOf: 1,
  results: const {
    1: [(21, 16)],
    2: [(21, 19)],
    3: [(21, 19)],
    4: [(21, 18)],
    5: [(21, 19)],
  },
);

/// A final e a disputa de 3º que o "todos contra todos" cria em cima da tabela.
List<TournamentMatchCardViewModel> roundRobinFinals({
  String pool = 'B',
  bool thirdPlace = true,
}) => [
  groupGame(
    '',
    '',
    number: 90,
    pool: '',
    type: 'Final',
    descA: '1º Grupo $pool',
    descB: '2º Grupo $pool',
  ),
  if (thirdPlace)
    groupGame(
      '',
      '',
      number: 91,
      pool: '',
      type: 'Third Place',
      descA: '3º Grupo $pool',
      descB: '4º Grupo $pool',
    ),
];

/// Um grupo de quatro duplas sem ninguém conhecido.
List<TournamentMatchCardViewModel> otherGroup(
  String pool, {
  required int from,
  bool done = true,
}) {
  const pairs = [(1, 2), (3, 4), (1, 3), (2, 4), (1, 4), (2, 3)];
  return [
    for (final (i, p) in pairs.indexed)
      groupGame(
        '$pool${p.$1}',
        '$pool${p.$2}',
        number: from + i,
        round: i ~/ 2 + 1,
        pool: pool,
        sets: done || i < 4 ? const [(21, 15), (21, 17)] : const [],
      ),
  ];
}

/// Quartas ainda com vagas por descrição.
List<TournamentMatchCardViewModel> grupoCrossing() => [
  for (final (i, slot) in const [
    ('1º Grupo A', '2º Grupo B'),
    ('1º Grupo C', '2º Grupo D'),
    ('2º Grupo A', '1º Grupo B'),
    ('2º Grupo C', '1º Grupo D'),
  ].indexed)
    groupGame('', '', number: 60 + i, pool: '', descA: slot.$1, descB: slot.$2),
];

/// Abre a seção Grupo pelo dock, num celular.
Future<void> pumpGrupo(
  WidgetTester tester,
  List<TournamentMatchCardViewModel> cards, {
  TournamentDetail? tournament,
  Size size = const Size(390, 844),
  double textScale = 1,
  double pixelRatio = 1,
  bool disableAnimations = true,
}) async {
  await pumpPasse(
    tester,
    passeApp(
      cards,
      tournament: tournament ?? grupoTournament(),
      textScale: textScale,
      disableAnimations: disableAnimations,
    ),
    size: size,
    pixelRatio: pixelRatio,
  );
  await tester.tap(find.byKey(Key('focus-dock-${FocusSection.grupo.name}')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}
