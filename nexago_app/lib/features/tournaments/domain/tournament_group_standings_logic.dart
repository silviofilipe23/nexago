import '../../../core/sports/sport_catalog.dart' show SetsGamesProfile;
import 'tournament_match.dart';
import 'tournament_match_display.dart' show matchScoringProfile;
import 'tournament_match_card_view_model.dart';
import 'tournament_match_status.dart';
import 'tournament_matches_logic.dart';

class TournamentPoolTeamStats {
  const TournamentPoolTeamStats({
    required this.teamId,
    required this.wins,
    required this.losses,
    required this.setsWon,
    required this.setsLost,
    required this.gamesWon,
    required this.gamesLost,
  });

  final String teamId;
  final int wins;
  final int losses;
  final int setsWon;
  final int setsLost;
  final int gamesWon;
  final int gamesLost;
}

class TournamentPoolStandingsRow {
  const TournamentPoolStandingsRow({
    required this.rank,
    required this.teamId,
    required this.displayName,
    required this.wins,
    required this.losses,
    required this.setsWon,
    required this.setsLost,
    required this.gamesWon,
    required this.gamesLost,
    required this.points,
    required this.qualifies,
    required this.isAthleteTeam,
  });

  final int rank;
  final String teamId;
  final String displayName;
  final int wins;
  final int losses;
  final int setsWon;
  final int setsLost;

  /// Pontos feitos (PF) — soma dos pontos de todos os sets do grupo. Fica em 0
  /// quando o placar foi lançado só como contagem de sets, sem detalhe de pontos.
  final int gamesWon;

  /// Pontos tomados (PT) — contraparte de [gamesWon].
  final int gamesLost;

  final int points;
  final bool qualifies;
  final bool isAthleteTeam;

  String get setsForDisplay => '$setsWon-$setsLost';

  /// Saldo de pontos (SP) — é o 1º desempate da classificação, depois das
  /// vitórias, em `computePoolStandings`.
  int get pointsDiff => gamesWon - gamesLost;

  String get pointsDiffLabel =>
      pointsDiff > 0 ? '+$pointsDiff' : '$pointsDiff';
}

class TournamentPoolStandingsGroup {
  const TournamentPoolStandingsGroup({
    required this.poolId,
    required this.poolLabel,
    required this.rows,
    required this.teamCount,
    required this.matchCount,
    required this.isComplete,
    this.isGames = false,
  });

  final String poolId;
  final String poolLabel;
  final List<TournamentPoolStandingsRow> rows;
  final int teamCount;
  final int matchCount;
  final bool isComplete;

  /// Grupo de partidas de games: a tabela fala em games (GF/GT/SG), não pontos.
  final bool isGames;
}

class _MatchScore {
  const _MatchScore({
    required this.setsA,
    required this.setsB,
    required this.gamesA,
    required this.gamesB,
  });

  final int setsA;
  final int setsB;
  final int gamesA;
  final int gamesB;
}

class _TeamStatsMutable {
  _TeamStatsMutable(this.teamId);

  final String teamId;
  int wins = 0;
  int matchesPlayed = 0;
  int setsWon = 0;
  int setsLost = 0;
  int gamesWon = 0;
  int gamesLost = 0;
  int h2hWins = 0;
}

class _PlayedMatch {
  const _PlayedMatch({
    required this.winnerId,
    required this.teamAId,
    required this.teamBId,
    required this.score,
  });

  final String winnerId;
  final String teamAId;
  final String teamBId;
  final _MatchScore score;
}

bool isGroupStageMatch(TournamentMatch match) {
  final matchType = match.matchType.trim().toLowerCase();
  return match.isGroupMatch ||
      matchType == 'group' ||
      matchType == 'groups';
}

_MatchScore? parseGroupMatchScore(TournamentMatch match) {
  final teamAId = match.teamAId.trim();
  final teamBId = match.teamBId.trim();
  final winnerId = match.winnerId?.trim() ?? '';

  if (match.sets.isNotEmpty) {
    var setsA = 0;
    var setsB = 0;
    var gamesA = 0;
    var gamesB = 0;
    for (final set in match.sets) {
      final a = set.a;
      final b = set.b;
      gamesA += a < 0 ? 0 : a;
      gamesB += b < 0 ? 0 : b;
      if (a > b) {
        setsA++;
      } else if (b > a) {
        setsB++;
      }
    }
    if (setsA > 0 || setsB > 0 || gamesA > 0 || gamesB > 0) {
      return _MatchScore(
        setsA: setsA,
        setsB: setsB,
        gamesA: gamesA,
        gamesB: gamesB,
      );
    }
  }

  final ra = int.tryParse(match.resultA.trim());
  final rb = int.tryParse(match.resultB.trim());
  if (ra != null && rb != null && (ra > 0 || rb > 0)) {
    return _MatchScore(
      setsA: ra < 0 ? 0 : ra,
      setsB: rb < 0 ? 0 : rb,
      gamesA: 0,
      gamesB: 0,
    );
  }

  if (winnerId.isNotEmpty && winnerId == teamAId) {
    return const _MatchScore(setsA: 1, setsB: 0, gamesA: 0, gamesB: 0);
  }
  if (winnerId.isNotEmpty && winnerId == teamBId) {
    return const _MatchScore(setsA: 0, setsB: 1, gamesA: 0, gamesB: 0);
  }
  return null;
}

int expectedGroupMatchCount(int teamCount) {
  if (teamCount < 2) return 0;
  return (teamCount * (teamCount - 1)) ~/ 2;
}

bool isPoolRoundRobinComplete(
  String poolId,
  List<String> teamIds,
  List<TournamentMatch> matches,
) {
  final expected = expectedGroupMatchCount(teamIds.length);
  if (expected == 0) return teamIds.isNotEmpty;

  final completed = matches.where((match) {
    if (!isGroupStageMatch(match)) return false;
    if (match.poolId.trim() != poolId) return false;
    return TournamentMatchStatus.isCompleted(match.status) &&
        (match.winnerId?.trim().isNotEmpty ?? false);
  }).length;

  return completed >= expected;
}

/// Grupo de games: alguma partida do pool tem perfil efetivo `sets_games`.
bool isGamesPool(String poolId, List<TournamentMatch> matches) => matches.any(
  (m) =>
      m.poolId.trim() == poolId &&
      matchScoringProfile(m) is SetsGamesProfile,
);

List<String> computePoolStandings(
  String poolId,
  List<String> teamIds,
  List<TournamentMatch> matches,
) {
  final ids = teamIds.map((id) => id.trim()).where((id) => id.isNotEmpty).toList();
  if (ids.isEmpty) return [];

  final seedIndex = <String, int>{
    for (var i = 0; i < ids.length; i++) ids[i]: i,
  };

  final stats = <String, _TeamStatsMutable>{
    for (final teamId in ids) teamId: _TeamStatsMutable(teamId),
  };

  final played = <_PlayedMatch>[];

  for (final match in matches) {
    if (!isGroupStageMatch(match)) continue;
    if (match.poolId.trim() != poolId) continue;
    if (!TournamentMatchStatus.isCompleted(match.status)) continue;

    final winnerId = match.winnerId?.trim() ?? '';
    final teamAId = match.teamAId.trim();
    final teamBId = match.teamBId.trim();
    if (winnerId.isEmpty || teamAId.isEmpty || teamBId.isEmpty) continue;
    if (!stats.containsKey(teamAId) || !stats.containsKey(teamBId)) continue;

    final score = parseGroupMatchScore(match);
    if (score == null) continue;

    stats[winnerId]!.wins++;

    final aStats = stats[teamAId]!;
    final bStats = stats[teamBId]!;
    aStats.setsWon += score.setsA;
    aStats.setsLost += score.setsB;
    aStats.gamesWon += score.gamesA;
    aStats.gamesLost += score.gamesB;
    bStats.setsWon += score.setsB;
    bStats.setsLost += score.setsA;
    bStats.gamesWon += score.gamesB;
    bStats.gamesLost += score.gamesA;

    played.add(
      _PlayedMatch(
        winnerId: winnerId,
        teamAId: teamAId,
        teamBId: teamBId,
        score: score,
      ),
    );
  }

  // Grupo de games (spec multiesporte, standings por tipo): saldo de sets antes
  // do saldo de games.
  final games = isGamesPool(poolId, matches);
  int setDiffOf(String id) {
    final s = stats[id];
    return games && s != null ? s.setsWon - s.setsLost : 0;
  }

  int winsOf(String id) => stats[id]?.wins ?? 0;
  int pointDiffOf(String id) {
    final s = stats[id];
    return s == null ? 0 : s.gamesWon - s.gamesLost;
  }

  for (final game in played) {
    if (winsOf(game.teamAId) != winsOf(game.teamBId)) continue;
    if (setDiffOf(game.teamAId) != setDiffOf(game.teamBId)) continue;
    if (pointDiffOf(game.teamAId) != pointDiffOf(game.teamBId)) continue;
    final aStats = stats[game.teamAId]!;
    final bStats = stats[game.teamBId]!;
    if (game.winnerId == game.teamAId) {
      aStats.h2hWins++;
    } else {
      bStats.h2hWins++;
    }
  }

  final entries = stats.values.toList()
    ..sort((a, b) {
      if (b.wins != a.wins) return b.wins.compareTo(a.wins);
      final setDiff = setDiffOf(b.teamId) - setDiffOf(a.teamId);
      if (setDiff != 0) return setDiff;
      final gameDiffA = a.gamesWon - a.gamesLost;
      final gameDiffB = b.gamesWon - b.gamesLost;
      if (gameDiffB != gameDiffA) return gameDiffB.compareTo(gameDiffA);
      if (b.h2hWins != a.h2hWins) return b.h2hWins.compareTo(a.h2hWins);
      return (seedIndex[a.teamId] ?? 0).compareTo(seedIndex[b.teamId] ?? 0);
    });

  return entries.map((entry) => entry.teamId).toList();
}

Map<String, TournamentPoolTeamStats> computePoolTeamStats(
  String poolId,
  List<String> teamIds,
  List<TournamentMatch> matches,
) {
  final ids = teamIds.map((id) => id.trim()).where((id) => id.isNotEmpty).toList();
  final stats = <String, _TeamStatsMutable>{
    for (final teamId in ids) teamId: _TeamStatsMutable(teamId),
  };

  for (final match in matches) {
    if (!isGroupStageMatch(match)) continue;
    if (match.poolId.trim() != poolId) continue;
    if (!TournamentMatchStatus.isCompleted(match.status)) continue;

    final winnerId = match.winnerId?.trim() ?? '';
    final teamAId = match.teamAId.trim();
    final teamBId = match.teamBId.trim();
    if (winnerId.isEmpty || teamAId.isEmpty || teamBId.isEmpty) continue;
    if (!stats.containsKey(teamAId) || !stats.containsKey(teamBId)) continue;

    final score = parseGroupMatchScore(match);
    if (score == null) continue;

    stats[winnerId]!.wins++;
    stats[teamAId]!.matchesPlayed++;
    stats[teamBId]!.matchesPlayed++;

    final aStats = stats[teamAId]!;
    final bStats = stats[teamBId]!;
    aStats.setsWon += score.setsA;
    aStats.setsLost += score.setsB;
    aStats.gamesWon += score.gamesA;
    aStats.gamesLost += score.gamesB;
    bStats.setsWon += score.setsB;
    bStats.setsLost += score.setsA;
    bStats.gamesWon += score.gamesB;
    bStats.gamesLost += score.gamesA;
  }

  return {
    for (final entry in stats.entries)
      entry.key: TournamentPoolTeamStats(
        teamId: entry.key,
        wins: entry.value.wins,
        losses: entry.value.matchesPlayed - entry.value.wins,
        setsWon: entry.value.setsWon,
        setsLost: entry.value.setsLost,
        gamesWon: entry.value.gamesWon,
        gamesLost: entry.value.gamesLost,
      ),
  };
}

List<String> teamIdsInPool(List<TournamentMatch> poolMatches) {
  final ordered = <String>[];
  final seen = <String>{};
  final sorted = [...poolMatches]..sort((a, b) => a.matchNumber.compareTo(b.matchNumber));
  for (final match in sorted) {
    for (final teamId in [match.teamAId.trim(), match.teamBId.trim()]) {
      if (teamId.isEmpty || seen.contains(teamId)) continue;
      seen.add(teamId);
      ordered.add(teamId);
    }
  }
  return ordered;
}

String poolLabelForId(String poolId) {
  final trimmed = poolId.trim();
  if (trimmed.isEmpty) return 'Geral';
  if (trimmed.toLowerCase().startsWith('grupo')) return trimmed;
  return 'Grupo $trimmed';
}

bool isResolvedTeamDisplayName(String teamId, String candidate) {
  final id = teamId.trim();
  final name = candidate.trim();
  return id.isNotEmpty && name.isNotEmpty && name != id;
}

Map<String, String> teamDisplayNamesByIdFromCards(
  Map<String, TournamentMatchCardViewModel> cardsById,
) {
  final names = <String, String>{};

  void put(String teamId, String? candidate) {
    final id = teamId.trim();
    final name = candidate?.trim() ?? '';
    if (!isResolvedTeamDisplayName(id, name)) return;
    final existing = names[id];
    if (existing == null || !isResolvedTeamDisplayName(id, existing)) {
      names[id] = name;
    }
  }

  for (final card in cardsById.values) {
    final match = card.match;
    put(match.teamAId, card.teamA.displayName);
    put(match.teamBId, card.teamB.displayName);
    put(match.teamAId, match.teamADescription);
    put(match.teamBId, match.teamBDescription);
  }

  return names;
}

Map<String, String> mergeTeamDisplayNameMaps(
  Map<String, String> primary,
  Map<String, String> secondary,
) {
  if (secondary.isEmpty) return primary;
  final merged = Map<String, String>.from(primary);
  for (final entry in secondary.entries) {
    if (!isResolvedTeamDisplayName(entry.key, entry.value)) continue;
    final existing = merged[entry.key] ?? '';
    // Prefere o nome mais completo quando os dois já estão resolvidos
    // (ex.: "Ana / Bia" vence um rótulo curto do card).
    if (!isResolvedTeamDisplayName(entry.key, existing) ||
        entry.value.trim().length > existing.trim().length) {
      merged[entry.key] = entry.value;
    }
  }
  return merged;
}

String teamDisplayNameFromCards({
  required String teamId,
  required List<TournamentMatch> poolMatches,
  required Map<String, TournamentMatchCardViewModel> cardsById,
  Map<String, String>? teamNamesById,
}) {
  final id = teamId.trim();
  if (id.isEmpty) return '';

  final resolvedNames = teamNamesById ?? teamDisplayNamesByIdFromCards(cardsById);
  final cached = resolvedNames[id];
  if (cached != null && isResolvedTeamDisplayName(id, cached)) {
    return cached;
  }

  for (final card in cardsById.values) {
    final match = card.match;
    if (match.teamAId.trim() == id) {
      final name = card.teamA.displayName.trim();
      if (isResolvedTeamDisplayName(id, name)) return name;
    }
    if (match.teamBId.trim() == id) {
      final name = card.teamB.displayName.trim();
      if (isResolvedTeamDisplayName(id, name)) return name;
    }
  }

  for (final match in poolMatches) {
    if (match.teamAId.trim() == id) {
      final desc = match.teamADescription?.trim();
      if (desc != null && isResolvedTeamDisplayName(id, desc)) return desc;
    }
    if (match.teamBId.trim() == id) {
      final desc = match.teamBDescription?.trim();
      if (desc != null && isResolvedTeamDisplayName(id, desc)) return desc;
    }
  }

  return id;
}

/// [overallQualifiers] > 0 liga o modo "melhores campanhas": a zona de
/// classificação deixa de ser os N primeiros do grupo e passa a ser quem já
/// está no mata-mata ([knockoutTeamIds], de `knockoutTeamIdsOf`).
///
/// [extraQualifiers] (X) > 0, sem [overallQualifiers], liga "N por grupo + os
/// X melhores Q-ésimos" (Q = [qualifiersPerGroup]): 1…Q−1 de todo grupo ficam
/// na zona; a Q-ésima só entra quando está no mata-mata ou, com TODOS os
/// grupos encerrados, entre as X melhores de `rankPlaceAcrossGroups`. Por isso
/// [poolMatches] precisa trazer TODOS os grupos da categoria nesse modo.
List<TournamentPoolStandingsGroup> buildPoolStandingsGroups({
  required List<TournamentMatch> poolMatches,
  required Map<String, TournamentMatchCardViewModel> cardsById,
  required int qualifiersPerGroup,
  required Set<String> athleteTeamIds,
  Map<String, String> resolvedTeamNamesById = const {},
  int overallQualifiers = 0,
  int extraQualifiers = 0,
  Set<String> knockoutTeamIds = const {},
}) {
  final groups = _buildPoolStandingsGroups(
    poolMatches: poolMatches,
    cardsById: cardsById,
    qualifiersPerGroup: qualifiersPerGroup,
    athleteTeamIds: athleteTeamIds,
    resolvedTeamNamesById: resolvedTeamNamesById,
    overallQualifiers: overallQualifiers,
    extraQualifiers: extraQualifiers,
    knockoutTeamIds: knockoutTeamIds,
  );
  if (overallQualifiers > 0 || extraQualifiers <= 0) return groups;

  final best = bestExtraQualifierIdsOf(
    groups,
    qualifiersPerGroup: qualifiersPerGroup,
    extraQualifiers: extraQualifiers,
  );
  if (best == null || best.isEmpty) return groups;
  return [
    for (final group in groups)
      TournamentPoolStandingsGroup(
        poolId: group.poolId,
        poolLabel: group.poolLabel,
        rows: [
          for (final row in group.rows)
            best.contains(row.teamId) && !row.qualifies
                ? _rowQualifying(row)
                : row,
        ],
        teamCount: group.teamCount,
        matchCount: group.matchCount,
        isComplete: group.isComplete,
        isGames: group.isGames,
      ),
  ];
}

TournamentPoolStandingsRow _rowQualifying(TournamentPoolStandingsRow row) =>
    TournamentPoolStandingsRow(
      rank: row.rank,
      teamId: row.teamId,
      displayName: row.displayName,
      wins: row.wins,
      losses: row.losses,
      setsWon: row.setsWon,
      setsLost: row.setsLost,
      gamesWon: row.gamesWon,
      gamesLost: row.gamesLost,
      points: row.points,
      qualifies: true,
      isAthleteTeam: row.isAthleteTeam,
    );

/// `x/px` contra `y/py` sem ponto flutuante, melhor primeiro. Quem não jogou
/// entra com média zero — porte de `compareAverageDesc`
/// (`functions/src/group-standings.ts`).
int _compareAverageDesc(int x, int px, int y, int py) =>
    y * (px < 1 ? 1 : px) - x * (py < 1 ? 1 : py);

/// Campanha de [a] contra a de [b], melhor primeiro, tudo por MÉDIA por jogo:
/// aproveitamento; só em esporte de sets/games o saldo de sets; saldo de
/// pontos; pontos feitos. Porte de `compareCampaignDesc` do servidor.
int _compareCampaignDesc(
  TournamentPoolStandingsRow a,
  TournamentPoolStandingsRow b, {
  required bool usesSets,
}) {
  final playedA = a.wins + a.losses;
  final playedB = b.wins + b.losses;
  final byWins = _compareAverageDesc(a.wins, playedA, b.wins, playedB);
  if (byWins != 0) return byWins;
  if (usesSets) {
    final bySets = _compareAverageDesc(
      a.setsWon - a.setsLost,
      playedA,
      b.setsWon - b.setsLost,
      playedB,
    );
    if (bySets != 0) return bySets;
  }
  final byDiff = _compareAverageDesc(a.pointsDiff, playedA, b.pointsDiff, playedB);
  if (byDiff != 0) return byDiff;
  return _compareAverageDesc(a.gamesWon, playedA, b.gamesWon, playedB);
}

/// As duplas que terminaram na colocação [place] (1-based) de cada grupo, da
/// melhor campanha à pior — porte de `rankQualifiersAcrossGroups`
/// (`functions/src/group-standings.ts`). Empate total: a ordem dos grupos
/// ([groups] na ordem A, B, C…). Grupo sem essa colocação fica de fora.
///
/// Não olha se os grupos terminaram: com grupo em andamento a lista é só
/// parcial — ver [bestExtraQualifierIdsOf].
List<String> rankPlaceAcrossGroups(
  List<TournamentPoolStandingsGroup> groups,
  int place,
) {
  if (place < 1) return const [];
  final usesSets = groups.any((g) => g.isGames);
  final entries = <({TournamentPoolStandingsRow row, int groupIndex})>[
    for (var i = 0; i < groups.length; i++)
      if (groups[i].rows.length >= place)
        (row: groups[i].rows[place - 1], groupIndex: i),
  ];
  entries.sort((a, b) {
    final byCampaign = _compareCampaignDesc(a.row, b.row, usesSets: usesSets);
    return byCampaign != 0 ? byCampaign : a.groupIndex - b.groupIndex;
  });
  return [for (final e in entries) e.row.teamId];
}

/// As X melhores Q-ésimas (Q = [qualifiersPerGroup], X = [extraQualifiers]).
/// `null` enquanto algum grupo não terminou: antes disso a Q-ésima está "em
/// disputa" e nada pode ser afirmado.
Set<String>? bestExtraQualifierIdsOf(
  List<TournamentPoolStandingsGroup> groups, {
  required int qualifiersPerGroup,
  required int extraQualifiers,
}) {
  if (extraQualifiers <= 0 || qualifiersPerGroup < 2) return null;
  if (!isGroupStageCompleteForCategory(groups)) return null;
  return rankPlaceAcrossGroups(groups, qualifiersPerGroup)
      .take(extraQualifiers)
      .toSet();
}

List<TournamentPoolStandingsGroup> _buildPoolStandingsGroups({
  required List<TournamentMatch> poolMatches,
  required Map<String, TournamentMatchCardViewModel> cardsById,
  required int qualifiersPerGroup,
  required Set<String> athleteTeamIds,
  required Map<String, String> resolvedTeamNamesById,
  required int overallQualifiers,
  required int extraQualifiers,
  required Set<String> knockoutTeamIds,
}) {
  if (poolMatches.isEmpty) return const [];

  final teamNamesById = mergeTeamDisplayNameMaps(
    teamDisplayNamesByIdFromCards(cardsById),
    resolvedTeamNamesById,
  );
  final poolGroups = groupMatchesByPool(poolMatches);
  final safeQualifiers = qualifiersPerGroup < 1 ? 2 : qualifiersPerGroup;

  return poolGroups.map((group) {
    final first = group.matches.first;
    final effectivePoolId =
        first.poolId.trim().isEmpty ? 'Geral' : first.poolId.trim();
    final teamIds = teamIdsInPool(group.matches);
    final rankedIds =
        computePoolStandings(effectivePoolId, teamIds, group.matches);
    final statsByTeam =
        computePoolTeamStats(effectivePoolId, teamIds, group.matches);
    final isComplete = isPoolRoundRobinComplete(
      effectivePoolId,
      teamIds,
      group.matches,
    );

    final rows = <TournamentPoolStandingsRow>[];
    for (var i = 0; i < rankedIds.length; i++) {
      final teamId = rankedIds[i];
      final stats = statsByTeam[teamId]!;
      final rank = i + 1;
      rows.add(
        TournamentPoolStandingsRow(
          rank: rank,
          teamId: teamId,
          displayName: teamDisplayNameFromCards(
            teamId: teamId,
            poolMatches: group.matches,
            cardsById: cardsById,
            teamNamesById: teamNamesById,
          ),
          wins: stats.wins,
          losses: stats.losses,
          setsWon: stats.setsWon,
          setsLost: stats.setsLost,
          gamesWon: stats.gamesWon,
          gamesLost: stats.gamesLost,
          points: stats.wins * 2,
          qualifies: _qualifiesByRank(
            rank: rank,
            teamId: teamId,
            qualifiersPerGroup: safeQualifiers,
            overallQualifiers: overallQualifiers,
            extraQualifiers: extraQualifiers,
            knockoutTeamIds: knockoutTeamIds,
          ),
          isAthleteTeam: athleteTeamIds.contains(teamId),
        ),
      );
    }

    return TournamentPoolStandingsGroup(
      poolId: effectivePoolId,
      poolLabel: group.poolLabel,
      rows: rows,
      teamCount: teamIds.length,
      matchCount: group.matches.length,
      isComplete: isComplete,
      isGames: isGamesPool(effectivePoolId, group.matches),
    );
  }).toList();
}

/// Zona verde antes de comparar os grupos. Melhores campanhas: a posição no
/// grupo não garante vaga — só destaca quem o servidor já escalou no
/// mata-mata. Vagas extras: 1…Q−1 direto; a Q-ésima só se já está no
/// mata-mata (as X melhores entram depois, em `buildPoolStandingsGroups`).
bool _qualifiesByRank({
  required int rank,
  required String teamId,
  required int qualifiersPerGroup,
  required int overallQualifiers,
  required int extraQualifiers,
  required Set<String> knockoutTeamIds,
}) {
  if (overallQualifiers > 0) return knockoutTeamIds.contains(teamId);
  if (extraQualifiers > 0 && qualifiersPerGroup >= 2) {
    if (rank < qualifiersPerGroup) return true;
    return rank == qualifiersPerGroup && knockoutTeamIds.contains(teamId);
  }
  return rank <= qualifiersPerGroup;
}

bool isGroupStageCompleteForCategory(List<TournamentPoolStandingsGroup> groups) {
  if (groups.isEmpty) return false;
  return groups.every((group) => group.isComplete);
}
