import '../../../domain/category_ops/category_ops_models.dart';
import '../../../domain/match_ops/match_ops_models.dart';
import '../../../../tournaments/domain/tournament_match.dart';
import '../../../../tournaments/domain/tournament_match_card_view_model.dart';

/// Regras puras dos cards de partida da Central (celular e tablet): fase,
/// placar, seed e nome das duplas. Ficam aqui para os dois cards lerem a
/// partida do mesmo jeito.

/// Fase da partida como o card mostra.
enum OrganizerMatchCardPhase { live, onCourt, finished, scheduled, unscheduled }

OrganizerMatchCardPhase organizerMatchCardPhaseOf(OrganizerMatchRow row) {
  if (row.isLive) return OrganizerMatchCardPhase.live;
  if (row.isFinished) return OrganizerMatchCardPhase.finished;
  final match = row.match;
  if (match.isOnCourt) return OrganizerMatchCardPhase.onCourt;
  final hasCourt = match.effectiveCourtLabel.trim().isNotEmpty;
  if (!hasCourt && match.scheduleTime == null) {
    return OrganizerMatchCardPhase.unscheduled;
  }
  return OrganizerMatchCardPhase.scheduled;
}

/// Nome da dupla: o do card enriquecido, senão a descrição, senão o id.
String organizerMatchTeamLabel({
  required TournamentMatch match,
  required bool sideA,
  TournamentMatchCardTeamViewModel? enrichedTeam,
}) {
  final enrichedName = enrichedTeam?.displayName.trim() ?? '';
  if (enrichedName.isNotEmpty &&
      enrichedName != 'Equipe A' &&
      enrichedName != 'Equipe B') {
    return enrichedName;
  }
  final desc =
      (sideA ? match.teamADescription : match.teamBDescription)?.trim();
  if (desc != null && desc.isNotEmpty) return desc;
  final teamId = (sideA ? match.teamAId : match.teamBId).trim();
  if (teamId.isNotEmpty) return teamId;
  return 'A definir';
}

/// Jogadores da dupla a partir do nome "Fulano / Beltrano" (sem foto).
(OrganizerCategoryPlayerInfo, OrganizerCategoryPlayerInfo)
    organizerMatchPlayersFromLabel(String teamLabel) {
  final names = teamLabel
      .split('/')
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();
  final key = teamLabel.hashCode;

  OrganizerCategoryPlayerInfo playerAt(int index, String name) {
    return OrganizerCategoryPlayerInfo(uid: 'match-$key-$index', name: name);
  }

  if (names.isEmpty) return (playerAt(0, '?'), playerAt(1, ''));
  if (names.length == 1) return (playerAt(0, names.first), playerAt(1, ''));
  return (playerAt(0, names[0]), playerAt(1, names[1]));
}

/// "Gustavo & Rodrigo": primeiro nome de cada jogador. Sem nomes, o rótulo
/// da dupla como veio.
String organizerMatchTeamFirstNames(
  (OrganizerCategoryPlayerInfo, OrganizerCategoryPlayerInfo) players, {
  required String fallback,
}) {
  String first(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.isEmpty ? '' : parts.first;
  }

  final n1 = first(players.$1.name);
  final n2 = first(players.$2.name);
  if (n1.isNotEmpty && n2.isNotEmpty && n1 != '?') return '$n1 & $n2';
  if (n1.isNotEmpty && n1 != '?') return n1;
  if (n2.isNotEmpty) return n2;
  return fallback;
}

/// Seed da dupla lido da descrição ("3 Fulano / Beltrano" ou "#3").
int? organizerMatchTeamSeed(TournamentMatch match, {required bool sideA}) {
  final d =
      (sideA ? match.teamADescription : match.teamBDescription)?.trim() ?? '';
  if (d.isEmpty) return null;
  final leading = RegExp(r'^(\d+)').firstMatch(d);
  if (leading != null) return int.tryParse(leading.group(1)!);
  final hash = RegExp(r'#\s*(\d+)').firstMatch(d);
  if (hash != null) return int.tryParse(hash.group(1)!);
  return null;
}

/// Quem saca: sem saque gravado, a dupla A.
bool organizerMatchIsServing(TournamentMatch match, {required bool sideA}) {
  final servingId = match.servingTeamId.trim();
  if (servingId.isEmpty) return sideA;
  return sideA ? servingId == match.teamAId : servingId == match.teamBId;
}

int organizerMatchSetsWon(TournamentMatch match, {required bool sideA}) {
  if (match.sets.isEmpty) {
    final raw = sideA ? match.resultA : match.resultB;
    return int.tryParse(raw.trim()) ?? 0;
  }
  var wins = 0;
  for (final set in match.sets) {
    if (sideA && set.a > set.b) wins++;
    if (!sideA && set.b > set.a) wins++;
  }
  return wins;
}

int organizerMatchCurrentSetScore(
  TournamentMatch match, {
  required bool sideA,
}) {
  final idx =
      match.currentSetIndex ?? (match.sets.isEmpty ? 0 : match.sets.length - 1);
  if (match.sets.isEmpty || idx < 0 || idx >= match.sets.length) return 0;
  final set = match.sets[idx];
  return sideA ? set.a : set.b;
}

/// Placar que o card destaca: sets vencidos na encerrada, pontos do set na
/// partida em andamento (ao vivo, ou em quadra com sets) e nada antes disso.
(int, int)? organizerMatchHeadlineScore(OrganizerMatchRow row) {
  final match = row.match;
  switch (organizerMatchCardPhaseOf(row)) {
    case OrganizerMatchCardPhase.finished:
      return (
        organizerMatchSetsWon(match, sideA: true),
        organizerMatchSetsWon(match, sideA: false),
      );
    case OrganizerMatchCardPhase.live:
      return (
        organizerMatchCurrentSetScore(match, sideA: true),
        organizerMatchCurrentSetScore(match, sideA: false),
      );
    case OrganizerMatchCardPhase.onCourt:
      if (match.sets.isEmpty) return null;
      return (
        organizerMatchCurrentSetScore(match, sideA: true),
        organizerMatchCurrentSetScore(match, sideA: false),
      );
    case OrganizerMatchCardPhase.scheduled:
    case OrganizerMatchCardPhase.unscheduled:
      return null;
  }
}
