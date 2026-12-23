import 'package:flutter/painting.dart' show Color;
import 'package:nexago_app/core/profiles/app_user_profile.dart'
    show initialsFromDisplayName;
import 'package:nexago_app/features/tournaments/domain/kob/kob_category.dart';
import 'package:nexago_app/features/tournaments/domain/podium/tournament_podium_view.dart';
import 'package:nexago_app/features/tournaments/domain/podium/tournament_podium_view_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_set.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';

import '../kob/kob_fixtures.dart';

/// O torneio de exemplo da tela de pódio ("Open de Verão Areia Viva"). Todos
/// os nomes são inventados.

const viewerUid = 'uid-Bia Rocha';

/// Elenco de cada equipe. Quem tem nome próprio está em [teamNames].
const rosters = <String, List<String>>{
  'carol': ['Carol Nunes', 'Dani Farias'],
  'bia': ['Bia Rocha', 'Lu Prado'],
  'tati': ['Tati Melo', 'Nina Costa'],
  'gabi': ['Gabi Torres', 'Mel Duarte'],
  'rosa': ['Rosa Lins', 'Ana Reis'],
  'leo': ['Léo Antunes', 'Caio Braga'],
  'davi': ['Davi Reis', 'Igor Sales'],
  'rafa': ['Rafa Lima', 'Ju Paes'],
  'enzo': ['Gabi Torres', 'Enzo Vidal'],
  'sacadas': ['Rafa Lima', 'Ju Paes', 'Davi Reis', 'Carol Nunes'],
  'areia': ['Léo Antunes', 'Lu Prado', 'Igor Sales', 'Dani Farias'],
  'bloqueio': ['Caio Braga', 'Tati Melo', 'Gabi Torres', 'Vini Moura'],
  'rede': ['Enzo Vidal', 'Bia Rocha', 'Nina Costa', 'Beto Luz'],
};

const teamNames = <String, String>{
  'sacadas': 'Sacadas do Cerrado',
  'areia': 'Areia Movediça',
  'bloqueio': 'Bloqueio Duplo',
  'rede': 'Rede Furada',
};

const soloNames = <String, String>{
  's-nina': 'Nina Costa',
  's-tati': 'Tati Melo',
  's-lu': 'Lu Prado',
  's-gabi': 'Gabi Torres',
};

TournamentMatchCardPlayerViewModel player(String name) =>
    TournamentMatchCardPlayerViewModel(
      initials: initialsFromDisplayName(name),
      avatarColor: const Color(0xFF123456),
      avatarUrl: 'https://exemplo/$name.jpg',
      name: name,
    );

/// Como o enriquecimento entrega: só os dois primeiros têm foto; o elenco
/// inteiro vem em `rosterNames`/`rosterUids`.
TournamentMatchCardTeamViewModel side(String teamId) {
  final roster = rosters[teamId];
  if (roster == null) {
    return TournamentMatchCardTeamViewModel(
      displayName: teamId,
      players: const [],
    );
  }
  return TournamentMatchCardTeamViewModel(
    displayName: teamNames[teamId] ?? roster.take(2).join(' / '),
    players: [for (final name in roster.take(2)) player(name)],
    rosterSize: roster.length,
    rosterNames: roster,
    rosterUids: [for (final name in roster) 'uid-$name'],
  );
}

/// Partida encerrada entre [a] e [b]; [sets] na ótica de A. Sem [sets] nem
/// [winner], a partida está por jogar.
TournamentMatchCardViewModel duel(
  String categoryId,
  int number,
  String type,
  String a,
  String b, {
  List<(int, int)> sets = const [],
  String? winner,
  String pool = '',
  int round = 1,
  String? status,
  String resultA = '',
  String resultB = '',
}) {
  final setsA = sets.where((s) => s.$1 > s.$2).length;
  final won =
      winner ?? (sets.isEmpty ? null : (setsA * 2 > sets.length ? a : b));
  return TournamentMatchCardViewModel(
    match: TournamentMatch(
      id: '$categoryId-$number',
      tournamentId: 't1',
      categoryId: categoryId,
      round: round,
      matchType: type,
      poolId: pool,
      teamAId: a,
      teamBId: b,
      status:
          status ??
          (won == null
              ? TournamentMatchStatus.scheduled
              : TournamentMatchStatus.completed),
      resultA: resultA,
      resultB: resultB,
      isGroupMatch: pool.isNotEmpty,
      matchNumber: number,
      winnerId: won,
      sets: [for (final (x, y) in sets) TournamentMatchSet(a: x, b: y)],
      bestOf: sets.length <= 1 ? 1 : 3,
    ),
    teamA: side(a),
    teamB: side(b),
  );
}

List<TournamentCategoryPrize> prizes(List<double> values) => [
  for (final (i, value) in values.indexed)
    TournamentCategoryPrize(position: '${i + 1}', value: value),
];

TournamentCategoryOffer offer(
  String id,
  String name, {
  String gender = '',
  int? teamSize,
  String format = '',
  bool genderFree = false,
  KobCategoryState? kob,
  List<double> prizeValues = const [],
}) => TournamentCategoryOffer(
  id: id,
  name: name,
  entryFee: 0,
  genderType: gender,
  teamSize: teamSize,
  bracketFormat: format,
  genderFree: genderFree,
  kob: kob,
  prizes: prizes(prizeValues),
);

final femOffer = offer(
  'fem',
  'Feminino Iniciante',
  gender: 'female',
  prizeValues: [900, 450, 150],
);
final mascOffer = offer(
  'masc',
  'Masculino Intermediário',
  gender: 'male',
  prizeValues: [1800, 900],
);
final mistoOffer = offer('misto', 'Misto Livre', gender: 'mixed');
final quartetoOffer = offer(
  'quarteto',
  'Quarteto Misto 4x4',
  gender: 'mixed',
  teamSize: 4,
  prizeValues: [1200, 600, 0],
);
final rainhaOffer = offer(
  'rainha',
  'Rainha da Praia',
  gender: 'female',
  teamSize: 1,
  format: 'king_of_beach',
  // Grupo único que leva direto à final.
  kob: const KobCategoryState(
    config: KobConfig(groupCount: 1, groupSize: 4, qualifiers: 0),
  ),
);

const enrollment = {
  'fem': 12,
  'masc': 14,
  'misto': 12,
  'quarteto': 8,
  'rainha': 8,
};

/// Feminino Iniciante. [key] permite gravar o nome no lugar do id (legado).
List<TournamentMatchCardViewModel> femCards([String key = 'fem']) => [
  // Grupo A: bia 1V 1D.
  duel(key, 1, 'group', 'tati', 'bia', pool: 'A', sets: [(21, 18)]),
  duel(key, 2, 'group', 'bia', 'gabi', pool: 'A', sets: [(21, 12)]),
  duel(key, 3, 'group', 'tati', 'gabi', pool: 'A', sets: [(21, 10)]),
  // Grupo B: carol 2V 0D.
  duel(key, 4, 'group', 'carol', 'rosa', pool: 'B', sets: [(21, 9)]),
  duel(key, 5, 'group', 'carol', 'nova', pool: 'B', sets: [(21, 11)]),
  duel(key, 6, 'group', 'rosa', 'nova', pool: 'B', sets: [(21, 17)]),
  duel(key, 7, 'Quarter-Final', 'carol', 'gabi', sets: [(21, 14)]),
  duel(key, 8, 'Quarter-Final', 'rosa', 'bia', sets: [(17, 21)]),
  duel(key, 9, 'Semi-Final', 'carol', 'tati', sets: [(21, 19)], round: 2),
  duel(key, 10, 'Semi-Final', 'bia', 'nova', sets: [(22, 20)], round: 2),
  duel(key, 11, 'Third Place', 'tati', 'nova', sets: [(21, 16)], round: 3),
  duel(
    key,
    12,
    'Final',
    'bia',
    'carol',
    sets: [(18, 21), (21, 17), (12, 15)],
    round: 3,
  ),
];

List<TournamentMatchCardViewModel> mascCards() => [
  duel('masc', 1, 'Semi-Final', 'leo', 'm3', sets: [(21, 12)]),
  duel('masc', 2, 'Semi-Final', 'davi', 'm4', sets: [(21, 15)]),
  duel('masc', 3, 'Final', 'leo', 'davi', sets: [(21, 16), (21, 19)], round: 2),
];

List<TournamentMatchCardViewModel> mistoCards() => [
  duel('misto', 1, 'Semi-Final', 'rafa', 'x3', sets: [(21, 12)]),
  duel('misto', 2, 'Semi-Final', 'enzo', 'x4', sets: [(21, 15)]),
  duel('misto', 3, 'Final', 'rafa', 'enzo', round: 2),
];

List<TournamentMatchCardViewModel> quartetoCards() => [
  duel('quarteto', 1, 'Semi-Final', 'sacadas', 'rede', sets: [(21, 12)]),
  duel('quarteto', 2, 'Semi-Final', 'areia', 'bloqueio', sets: [(21, 15)]),
  duel('quarteto', 3, 'Third Place', 'bloqueio', 'rede', sets: [(21, 18)]),
  duel('quarteto', 4, 'Final', 'sacadas', 'areia', sets: [(21, 16), (21, 19)]),
];

/// Rei/Rainha da Praia: Nina vence os três jogos do grupo; na final, Nina
/// (com Lu) ganha de Tati (com Gabi). O 3º lugar é a Lu.
List<TournamentMatchCardViewModel> rainhaCards() {
  const nina = 's-nina', tati = 's-tati', lu = 's-lu', gabi = 's-gabi';
  final matches = [
    kobMatch(
      id: 'r1',
      categoryId: 'rainha',
      sideA: [nina, tati],
      sideB: [lu, gabi],
      winner: 'A',
      score: (21, 10),
    ),
    kobMatch(
      id: 'r2',
      categoryId: 'rainha',
      round: 2,
      matchNumber: 2,
      sideA: [nina, lu],
      sideB: [tati, gabi],
      winner: 'A',
      score: (21, 19),
    ),
    kobMatch(
      id: 'r3',
      categoryId: 'rainha',
      round: 3,
      matchNumber: 3,
      sideA: [nina, gabi],
      sideB: [tati, lu],
      winner: 'B',
      score: (18, 21),
    ),
    kobMatch(
      id: 'rf',
      categoryId: 'rainha',
      matchNumber: 4,
      isFinal: true,
      sideA: [nina, lu],
      sideB: [tati, gabi],
      finalistA: nina,
      finalistB: tati,
      winner: 'A',
      score: (21, 17),
    ),
  ];
  return [for (final match in matches) kobCard(match, soloNames)];
}

TournamentDetail tournamentOf(List<TournamentCategoryOffer> offers) =>
    TournamentDetail(
      id: 't1',
      name: 'Open de Verão Areia Viva',
      location: 'Arena Areia Viva',
      city: 'Goiânia',
      dateLabel: '16–17 JAN 2027',
      startDate: DateTime(2027, 1, 16),
      endDate: DateTime(2027, 1, 17),
      categories: const [],
      format: TournamentFormat.dupla,
      priceLabel: '',
      priceValue: 0,
      spotsLeft: 0,
      spotsTotal: 0,
      status: TournamentListingStatus.ended,
      featured: false,
      enrolledCount: 0,
      liveMatchesNow: 0,
      sport: 'beachVolleyball',
      categoryOffers: offers,
    );

List<TournamentCategoryOffer> exampleOffers() => [
  femOffer,
  mascOffer,
  mistoOffer,
  quartetoOffer,
  rainhaOffer,
];

List<TournamentMatchCardViewModel> exampleCards() => [
  ...femCards(),
  ...mascCards(),
  ...mistoCards(),
  ...quartetoCards(),
  ...rainhaCards(),
];

PodiumScreenView screenOf({
  List<TournamentCategoryOffer>? offers,
  List<TournamentMatchCardViewModel>? cards,
  Map<String, String> viewer = const {},
  Map<String, int> counts = enrollment,
  Map<String, PodiumAwardView> awards = const {},
  String uid = viewerUid,
}) => buildPodiumScreenView(
  tournament: tournamentOf(offers ?? exampleOffers()),
  cards: cards ?? exampleCards(),
  viewerTeamIdsByCategoryId: viewer,
  enrollmentCountByCategoryId: counts,
  awardByCategoryId: awards,
  viewerUid: uid,
);
