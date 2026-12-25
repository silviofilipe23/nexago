import 'package:flutter/material.dart';
import 'package:nexago_app/features/tournaments/domain/kob/kob_match_info.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_set.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';

const kobCategoryId = 'cat-rainha';

/// Chave de lado como o servidor grava: os dois ids em ordem.
String kobSideKey(List<String> side) {
  if (side.length < 2) return '';
  final sorted = [...side]..sort();
  return 'kobside_${sorted[0]}_${sorted[1]}';
}

/// Partida do Rei/Rainha da Praia. [winner] é `'A'`/`'B'`; [score] é o placar
/// do set único (pontos de A, pontos de B).
TournamentMatch kobMatch({
  required String id,
  required List<String> sideA,
  required List<String> sideB,
  int stage = 1,
  String groupId = 'A',
  int round = 1,
  int matchNumber = 1,
  bool isFinal = false,
  List<String> sitsOut = const [],
  String? winner,
  (int, int)? score,
  String? status,
  String finalistA = '',
  String finalistB = '',
  String? descriptionA,
  String? descriptionB,
  String categoryId = kobCategoryId,
  DateTime? scheduleTime,
  String? courtName,
}) {
  final keyA = kobSideKey(sideA);
  final keyB = kobSideKey(sideB);
  return TournamentMatch(
    id: id,
    tournamentId: 't1',
    categoryId: categoryId,
    round: round,
    matchType: isFinal ? 'kob_final' : 'kob_round',
    poolId: '',
    teamAId: keyA,
    teamBId: keyB,
    status: status ??
        (winner != null
            ? TournamentMatchStatus.completed
            : TournamentMatchStatus.scheduled),
    resultA: '',
    resultB: '',
    isGroupMatch: false,
    matchNumber: matchNumber,
    sets: score == null
        ? const []
        : [TournamentMatchSet(a: score.$1, b: score.$2)],
    winnerId: winner == null ? null : (winner == 'A' ? keyA : keyB),
    teamADescription: descriptionA ?? sideA.join(' / '),
    teamBDescription: descriptionB ?? sideB.join(' / '),
    scheduleTime: scheduleTime,
    courtName: courtName,
    kob: KobMatchInfo(
      stage: isFinal ? null : stage,
      groupId: isFinal ? 'F' : groupId,
      isFinal: isFinal,
      sideA: sideA,
      sideB: sideB,
      sitsOut: sitsOut,
      finalistA: finalistA,
      finalistB: finalistB,
    ),
  );
}

/// Vaga de uma fase ainda não montada: sem atletas, só os rótulos.
TournamentMatch kobVacancy({
  required String id,
  required String descriptionA,
  required String descriptionB,
  int stage = 2,
  String groupId = '2',
  int round = 1,
  int matchNumber = 1,
  bool isFinal = false,
}) {
  return kobMatch(
    id: id,
    sideA: const [],
    sideB: const [],
    stage: stage,
    groupId: groupId,
    round: round,
    matchNumber: matchNumber,
    isFinal: isFinal,
    descriptionA: descriptionA,
    descriptionB: descriptionB,
  );
}

TournamentMatchCardPlayerViewModel kobPlayer(String name) =>
    TournamentMatchCardPlayerViewModel(
      initials: name.substring(0, 1).toUpperCase(),
      avatarColor: const Color(0xFF123456),
      name: name,
    );

/// Card como o enriquecimento entrega: cada lado com os dois atletas na ordem
/// do elenco. [names] mapeia id da equipe solo → nome.
TournamentMatchCardViewModel kobCard(
  TournamentMatch match,
  Map<String, String> names,
) {
  TournamentMatchCardTeamViewModel side(List<String> ids, String? fallback) {
    if (ids.isEmpty) {
      return TournamentMatchCardTeamViewModel(
        displayName: fallback ?? 'A definir',
        players: const [],
      );
    }
    final players = [for (final id in ids) kobPlayer(names[id] ?? id)];
    return TournamentMatchCardTeamViewModel(
      displayName: players.map((p) => p.name).join(' / '),
      players: players,
    );
  }

  final info = match.kob!;
  return TournamentMatchCardViewModel(
    match: match,
    teamA: side(info.sideA, match.teamADescription),
    teamB: side(info.sideB, match.teamBDescription),
  );
}

/// Grupo de 4 completo: rodízio em que `a` vence os três jogos.
///
/// Mesmo caso de `kob-cases.json` ("grupo de 4 completo"): ordem a, d, b, c.
List<TournamentMatch> kobGroupOfFour({
  String groupId = 'A',
  List<String> ids = const ['a', 'b', 'c', 'd'],
  int firstMatchNumber = 1,
  bool lastPending = false,
}) {
  final [a, b, c, d] = ids;
  return [
    kobMatch(
      id: '$groupId-1',
      groupId: groupId,
      round: 1,
      matchNumber: firstMatchNumber,
      sideA: [a, d],
      sideB: [b, c],
      winner: 'A',
      score: (21, 10),
    ),
    kobMatch(
      id: '$groupId-2',
      groupId: groupId,
      round: 2,
      matchNumber: firstMatchNumber + 1,
      sideA: [a, b],
      sideB: [c, d],
      winner: 'A',
      score: (21, 15),
    ),
    kobMatch(
      id: '$groupId-3',
      groupId: groupId,
      round: 3,
      matchNumber: firstMatchNumber + 2,
      sideA: [a, c],
      sideB: [b, d],
      winner: lastPending ? null : 'A',
      score: lastPending ? null : (21, 18),
    ),
  ];
}
