import 'package:flutter/material.dart';
import 'package:nexago_app/core/sports/scoring_profile.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_set.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';

import '../bracket_plants_fixture.dart';

/// Um torneio de dupla eliminação JOGADO sobre uma das plantas reais do
/// servidor (`test/fixtures/bracket_plants.json`, exportadas de
/// `functions/src/bracket-definitions`).
///
/// A planta traz só a estrutura (tipo, rodada, fiação). Aqui ela ganha o que a
/// Cloud Function grava e o que acontece durante o evento:
///
/// - duplas nas entradas livres da chave (as que nenhuma partida alimenta);
/// - "Vencedor Jogo #N" / "Perdedor Jogo #N" nos lados que esperam resultado,
///   como `sourceDescription` em `category-bracket-builders.ts`;
/// - resultados em ordem de `matchNumber`, com vencedor e perdedor seguindo
///   `winnerAdvance` / `loserAdvance`.
class PlantSimulation {
  const PlantSimulation({
    required this.matches,
    required this.cardsById,
    required this.now,
  });

  final List<TournamentMatch> matches;
  final Map<String, TournamentMatchCardViewModel> cardsById;

  /// 25 min antes da primeira partida ainda não iniciada.
  final DateTime now;

  TournamentMatch match(int number) =>
      matches.firstWhere((m) => m.matchNumber == number);
}

const plantSimulationTournamentId = 't-dupla';
const plantSimulationCategoryId = 'cat-dupla';

/// Dupla da entrada [seed] (1 = primeira entrada livre da planta).
String plantTeamId(int seed) => 'dupla-$seed';

const _profile = SetsGamesProfile(
  bestOf: 1,
  gamesPerSet: 6,
  winByGames: 2,
  tiebreakAtGames: 6,
  tiebreakTo: 7,
  noAd: true,
  decidingSet: DecidingSet.full,
  superTiebreakTo: 10,
);

const _surnames = [
  'Brandão', 'Lima', 'Nunes', 'Farias', 'Rocha', 'Vidal', 'Paiva', 'Sena',
  'Leal', 'Duarte', 'Assis', 'Borba', 'Moura', 'Teles', 'Reis', 'Castro',
  'Matos', 'Prates', 'Dorta', 'Cruz', 'Barros', 'Alves', 'Zanin', 'Viana',
  'Lopes', 'Brito', 'Frade', 'Salles', 'Pinto', 'Godoy', 'Ramos', 'Aguiar',
  'Bastos', 'Campos', 'Dias', 'Esteves', 'Fontes', 'Guerra', 'Horta', 'Ibarra',
  'Jardim', 'Klein', 'Lacerda', 'Meira', 'Neves', 'Ortiz', 'Peixoto', 'Queiroz',
  'Rangel', 'Sodré', 'Tavares', 'Uchoa', 'Valente', 'Werneck', 'Xavier', 'Yamada',
  'Zago', 'Amaral', 'Bento', 'Cardoso', 'Dantas', 'Elias', 'Freitas', 'Gomes',
]; // dart format off

const _firstNames = [
  'Caio', 'Theo', 'Igor', 'Davi', 'Bruno', 'Enzo', 'Luan', 'Hugo',
  'Rafael', 'Otávio', 'Túlio', 'Fábio', 'André', 'Kauã', 'Pedro', 'Ivan',
]; // dart format off

const _avatarColors = [
  Color(0xFF3B5BDB),
  Color(0xFF0CA678),
  Color(0xFFAE3EC9),
  Color(0xFFE8590C),
  Color(0xFF1098AD),
  Color(0xFFD6336C),
];

/// "Brandão / Lima" para a entrada 1, "Nunes / Farias" para a 2…
String plantTeamName(int seed) {
  final i = (seed - 1) * 2;
  return '${_surnames[i % _surnames.length]} / '
      '${_surnames[(i + 1) % _surnames.length]}';
}

TournamentMatchCardTeamViewModel _teamViewModel(
  String teamId,
  String? description,
) {
  if (teamId.isEmpty) {
    final text = (description ?? '').trim();
    return TournamentMatchCardTeamViewModel(
      displayName: text.isEmpty ? 'A definir' : text,
      players: const [],
    );
  }
  final seed = int.parse(teamId.split('-').last);
  final i = (seed - 1) * 2;
  final names = [
    for (var p = 0; p < 2; p++)
      '${_firstNames[(i + p) % _firstNames.length]} '
          '${_surnames[(i + p) % _surnames.length]}',
  ];
  return TournamentMatchCardTeamViewModel(
    displayName: plantTeamName(seed),
    players: [
      for (var p = 0; p < 2; p++)
        TournamentMatchCardPlayerViewModel(
          initials: names[p].split(' ').map((w) => w[0]).join().toUpperCase(),
          avatarColor: _avatarColors[(i + p) % _avatarColors.length],
          name: names[p],
        ),
    ],
    rosterNames: names,
  );
}

int _seedOf(String teamId) => int.parse(teamId.split('-').last);

/// Joga a planta de [teams] duplas.
///
/// Partidas com número até [playedThrough] estão encerradas; as de [live]
/// estão em quadra. Vence a dupla de menor entrada, menos nas partidas de
/// [upsets], onde vence a outra. [courts] quadras, 20 min por faixa, a partir
/// das 08:00 (horário de Brasília).
PlantSimulation simulatePlant(
  int teams, {
  int playedThrough = 0,
  Set<int> live = const {},
  Set<int> upsets = const {},
  int courts = 4,
}) {
  final plant = [...loadBracketPlants()[teams]!]
    ..sort((a, b) => a.matchNumber.compareTo(b.matchNumber));

  // Quem alimenta cada lado, para o texto de espera.
  final feeders = <(int, String), String>{};
  for (final m in plant) {
    if (m.winnerAdvanceMatchNumber case final to?) {
      feeders[(to, m.winnerAdvanceSlot ?? '')] =
          'Vencedor Jogo #${m.matchNumber}';
    }
    if (m.loserAdvanceMatchNumber case final to?) {
      feeders[(to, m.loserAdvanceSlot ?? '')] =
          'Perdedor Jogo #${m.matchNumber}';
    }
  }

  // Duplas nas entradas livres, na ordem da planta.
  final slots = <(int, String), String>{};
  var seed = 0;
  for (final m in plant) {
    for (final side in const ['A', 'B']) {
      if (!feeders.containsKey((m.matchNumber, side))) {
        slots[(m.matchNumber, side)] = plantTeamId(++seed);
      }
    }
  }
  assert(seed == teams, 'planta $teams com $seed entradas livres');

  DateTime timeOf(int number) => DateTime.utc(
    2026,
    12,
    27,
    11,
  ).add(Duration(minutes: 20 * ((number - 1) ~/ courts)));

  final matches = <TournamentMatch>[];
  DateTime? firstOpen;
  for (final m in plant) {
    final n = m.matchNumber;
    final a = slots[(n, 'A')] ?? '';
    final b = slots[(n, 'B')] ?? '';
    final ready = a.isNotEmpty && b.isNotEmpty;
    final done = n <= playedThrough && ready;
    final onCourt = !done && live.contains(n) && ready;
    final time = timeOf(n);

    String? winner;
    var sets = const <TournamentMatchSet>[];
    if (done) {
      final favoriteIsA = _seedOf(a) < _seedOf(b);
      final aWins = upsets.contains(n) ? !favoriteIsA : favoriteIsA;
      winner = aWins ? a : b;
      final loser = aWins ? b : a;
      sets = [
        TournamentMatchSet(a: aWins ? 6 : 3 + n % 3, b: aWins ? 3 + n % 3 : 6),
      ];
      if (m.winnerAdvanceMatchNumber case final to?) {
        slots[(to, m.winnerAdvanceSlot ?? 'A')] = winner;
      }
      if (m.loserAdvanceMatchNumber case final to?) {
        slots[(to, m.loserAdvanceSlot ?? 'A')] = loser;
      }
    } else if (onCourt) {
      sets = const [TournamentMatchSet(a: 4, b: 3)];
    } else {
      firstOpen ??= time;
    }

    matches.add(
      TournamentMatch(
        id: 'm$n',
        tournamentId: plantSimulationTournamentId,
        categoryId: plantSimulationCategoryId,
        round: m.round,
        matchType: m.matchType,
        poolId: '',
        teamAId: a,
        teamBId: b,
        status: done
            ? TournamentMatchStatus.completed
            : onCourt
            ? TournamentMatchStatus.inProgress
            : TournamentMatchStatus.scheduled,
        resultA: '',
        resultB: '',
        isGroupMatch: false,
        matchNumber: n,
        sets: sets,
        winnerId: winner,
        scheduleTime: time,
        matchStartedAt: done || onCourt ? time : null,
        matchEndedAt: done ? time.add(const Duration(minutes: 18)) : null,
        teamADescription: a.isEmpty ? feeders[(n, 'A')] : null,
        teamBDescription: b.isEmpty ? feeders[(n, 'B')] : null,
        courtName: 'Quadra ${(n - 1) % courts + 1}',
        bestOf: 1,
        scoringProfile: _profile,
        winnerAdvanceMatchNumber: m.winnerAdvanceMatchNumber,
        winnerAdvanceSlot: m.winnerAdvanceSlot,
        loserAdvanceMatchNumber: m.loserAdvanceMatchNumber,
        loserAdvanceSlot: m.loserAdvanceSlot,
        queueStatus: onCourt ? 'on_court' : '',
      ),
    );
  }

  return PlantSimulation(
    matches: matches,
    cardsById: {
      for (final m in matches)
        m.id: TournamentMatchCardViewModel(
          match: m,
          teamA: _teamViewModel(m.teamAId, m.teamADescription),
          teamB: _teamViewModel(m.teamBId, m.teamBDescription),
        ),
    },
    now: (firstOpen ?? timeOf(plant.last.matchNumber + courts)).subtract(
      const Duration(minutes: 25),
    ),
  );
}
