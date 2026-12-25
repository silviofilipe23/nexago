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
      matchType: pool.isEmpty ? 'knockout' : 'Group',
      poolId: pool,
      teamAId: a,
      teamBId: b,
      teamADescription: descA,
      teamBDescription: descB,
      status: status ?? (sets.isEmpty ? 'Scheduled' : 'Completed'),
      resultA: '',
      resultB: '',
      isGroupMatch: pool.isNotEmpty,
      matchNumber: number,
      sets: [for (final s in sets) TournamentMatchSet(a: s.$1, b: s.$2)],
      winnerId: sets.isEmpty || status != null ? null : (setsA > setsB ? a : b),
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
