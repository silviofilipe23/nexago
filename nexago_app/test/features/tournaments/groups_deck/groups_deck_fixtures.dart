import 'package:flutter/painting.dart' show Color;
import 'package:nexago_app/features/tournaments/domain/tournament_group_standings_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_groups_deck_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_set.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';

/// Os dados do desenho aprovado do Deslize: Masculino B do "Open de Verão
/// Areia Viva", sábado 15:12. 16 duplas, 4 grupos de 4, melhor de 3; passam 2
/// por grupo às quartas, domingo 09:00. Todos os nomes são inventados.
///
/// Grupo A encerrado, B em andamento (o da dupla `b2`), C com o jogo 14 ao
/// vivo, D ainda por começar.

const deckCategoryId = 'mb';
const deckMyTeamId = 'b2';

/// Sábado 10/01/2026, 15:12 em São Paulo.
final deckNow = DateTime.utc(2026, 1, 10, 18, 12);

const deckTeams = <String, List<String>>{
  'a1': ['Felipe Antunes', 'Gustavo Reis'],
  'a2': ['André Pires', 'Vitor Salles'],
  'a3': ['Marcelo Dias', 'Paulo Neri'],
  'a4': ['João Castro', 'Renan Luz'],
  'b1': ['Caio Brandão', 'Léo Farias'],
  'b2': ['Lucas Prado', 'Rafael Moura'],
  'b3': ['Davi Rocha', 'Enzo Lima'],
  'b4': ['Igor Teles', 'Mateus Vaz'],
  'c1': ['Thiago Bessa', 'Otávio Maia'],
  'c2': ['Hugo Sena', 'Danilo Paz'],
  'c3': ['Kauã Mello', 'Pedro Ivo'],
  'c4': ['Alan Costa', 'Yuri Braga'],
  'd1': ['Nicolas Faria', 'Samuel Cruz'],
  'd2': ['Erick Bastos', 'Wesley Rios'],
  'd3': ['Diego Lobo', 'Fábio Motta'],
  'd4': ['Breno Assis', 'Caíque Dorn'],
};

String _initials(String name) {
  final words = name.split(' ');
  return '${words.first[0]}${words.last[0]}';
}

TournamentMatchCardTeamViewModel deckSide(String teamId) {
  final roster = deckTeams[teamId];
  if (roster == null) {
    return TournamentMatchCardTeamViewModel(
      displayName: teamId,
      players: const [],
    );
  }
  return TournamentMatchCardTeamViewModel(
    displayName: roster.join(' / '),
    players: [
      for (final name in roster)
        TournamentMatchCardPlayerViewModel(
          initials: _initials(name),
          avatarColor: const Color(0xFF123456),
          name: name,
        ),
    ],
    rosterNames: roster,
  );
}

/// O sábado do torneio. Trocável para o teste que desenha a tela com o
/// relógio de verdade: lá "hoje" precisa ser o dia dos jogos.
DateTime deckSaturday = DateTime.utc(2026, 1, 10);

/// Horário de parede de São Paulo no sábado do torneio ([day] 10) ou no
/// domingo (11), como instante.
DateTime deckAt(String clock, {int day = 10}) {
  final parts = clock.split(':');
  return deckSaturday.add(
    Duration(
      days: day - 10,
      hours: int.parse(parts[0]) + 3,
      minutes: int.parse(parts[1]),
    ),
  );
}

TournamentMatchCardViewModel deckMatch(
  int number,
  String pool,
  String a,
  String b,
  String clock,
  String court, {
  List<(int, int)> sets = const [],
  (int, int)? live,
  String categoryId = deckCategoryId,
  String type = 'group',
  int day = 10,
  String? winner,
}) {
  // [winner] sem sets é o resultado lançado sem placar (desistência).
  final won = sets.isEmpty
      ? winner
      : (sets.where((s) => s.$1 > s.$2).length * 2 > sets.length ? a : b);
  return TournamentMatchCardViewModel(
    match: TournamentMatch(
      id: '$categoryId-$number',
      tournamentId: 't1',
      categoryId: categoryId,
      round: 1,
      matchType: type,
      poolId: pool,
      teamAId: a,
      teamBId: b,
      status: live != null
          ? TournamentMatchStatus.inProgress
          : (won == null
              ? TournamentMatchStatus.scheduled
              : TournamentMatchStatus.completed),
      resultA: '',
      resultB: '',
      isGroupMatch: pool.isNotEmpty,
      matchNumber: number,
      winnerId: won,
      sets: [
        for (final (x, y) in sets) TournamentMatchSet(a: x, b: y),
        if (live != null) TournamentMatchSet(a: live.$1, b: live.$2),
      ],
      currentSetIndex: live == null ? null : 0,
      scheduleTime: deckAt(clock, day: day),
      matchStartedAt: live == null ? null : deckAt('15:02'),
      courtName: court,
      bestOf: 3,
    ),
    teamA: deckSide(a),
    teamB: deckSide(b),
  );
}

List<TournamentMatchCardViewModel> deckCards() => [
      deckMatch(1, 'A', 'a1', 'a2', '09:00', '1',
          sets: [(21, 18), (19, 21), (15, 11)]),
      deckMatch(2, 'A', 'a3', 'a4', '09:00', '2',
          sets: [(21, 16), (17, 21), (15, 9)]),
      deckMatch(3, 'B', 'b1', 'b2', '09:40', '1',
          sets: [(21, 18), (17, 21), (15, 12)]),
      deckMatch(4, 'B', 'b3', 'b4', '09:40', '2',
          sets: [(21, 18), (16, 21), (15, 11)]),
      deckMatch(5, 'A', 'a1', 'a3', '10:20', '1', sets: [(21, 15), (21, 17)]),
      deckMatch(6, 'A', 'a2', 'a4', '10:20', '2', sets: [(21, 17), (21, 14)]),
      deckMatch(7, 'B', 'b1', 'b4', '11:00', '1', sets: [(21, 14), (21, 16)]),
      deckMatch(8, 'B', 'b2', 'b3', '11:00', '2', sets: [(21, 17), (21, 19)]),
      deckMatch(9, 'A', 'a1', 'a4', '11:40', '1', sets: [(21, 12), (21, 16)]),
      deckMatch(10, 'A', 'a2', 'a3', '11:40', '2',
          sets: [(21, 19), (18, 21), (15, 13)]),
      deckMatch(11, 'C', 'c1', 'c2', '13:00', '3', sets: [(21, 17), (21, 16)]),
      deckMatch(12, 'C', 'c2', 'c3', '13:40', '3',
          sets: [(21, 19), (17, 21), (15, 10)]),
      deckMatch(13, 'C', 'c1', 'c4', '14:20', '3', sets: [(21, 13), (21, 17)]),
      deckMatch(14, 'C', 'c3', 'c4', '15:00', '3', live: (14, 11)),
      deckMatch(15, 'B', 'b2', 'b4', '15:40', '2'),
      deckMatch(16, 'B', 'b1', 'b3', '16:20', '1'),
      deckMatch(17, 'D', 'd1', 'd2', '16:00', '4'),
      deckMatch(18, 'D', 'd3', 'd4', '16:40', '4'),
      deckMatch(19, 'C', 'c1', 'c3', '16:40', '3'),
      deckMatch(20, 'C', 'c2', 'c4', '17:20', '3'),
      deckMatch(21, 'D', 'd1', 'd3', '17:20', '4'),
      deckMatch(22, 'D', 'd2', 'd4', '18:00', '4'),
      deckMatch(23, 'D', 'd1', 'd4', '18:40', '4'),
      deckMatch(24, 'D', 'd2', 'd3', '19:20', '4'),
      // As quartas já geradas, à espera dos classificados.
      for (var i = 0; i < 4; i++)
        deckMatch(
          25 + i,
          '',
          i == 0 ? 'a1' : '',
          i == 1 ? 'a2' : '',
          '09:00',
          '${i + 1}',
          type: 'Quarter-Final',
          day: 11,
        ),
    ];

/// A vista do Deslize para [cards], como a tela monta. [myTeamId] vazio é o
/// visitante.
GroupsDeckView deckViewOf(
  List<TournamentMatchCardViewModel> cards, {
  String myTeamId = deckMyTeamId,
  int qualifiersPerGroup = 2,
  int overallQualifiers = 0,
  int extraQualifiers = 0,
  Set<String> knockoutTeamIds = const {},
}) {
  final matches = [for (final card in cards) card.match];
  final cardsById = {for (final card in cards) card.match.id: card};
  final mine = {if (myTeamId.isNotEmpty) myTeamId};
  final groups = buildPoolStandingsGroups(
    poolMatches: [
      for (final m in matches)
        if (m.isPoolMatch) m,
    ],
    cardsById: cardsById,
    qualifiersPerGroup: qualifiersPerGroup,
    athleteTeamIds: mine,
    overallQualifiers: overallQualifiers,
    extraQualifiers: extraQualifiers,
    knockoutTeamIds: knockoutTeamIds,
  );
  return buildGroupsDeck(
    groups: groups,
    categoryMatches: matches,
    cardsById: cardsById,
    athleteTeamIds: mine,
    qualifiersPerGroup: qualifiersPerGroup,
    overallQualifiers: overallQualifiers,
    extraQualifiers: extraQualifiers,
    now: deckNow,
  );
}
