import '../../../tournaments/domain/tournament_match.dart';
import '../../../tournaments/domain/tournament_match_display.dart';
import '../../../tournaments/domain/tournament_match_status.dart';
import 'athlete_match_detail_models.dart';

const kMatchDetailFormWindow = 5;

List<bool> recentFormResultsForTeam({
  required List<TournamentMatch> matches,
  required String teamId,
  required String excludeMatchId,
  int limit = kMatchDetailFormWindow,
}) {
  final id = teamId.trim();
  final excludeId = excludeMatchId.trim();
  if (id.isEmpty || limit <= 0) return const [];

  final eligible = matches.where((match) {
    if (!TournamentMatchStatus.isCompleted(match.status)) return false;
    if (excludeId.isNotEmpty && match.id == excludeId) return false;
    if (playedAtForMatch(match) == null) return false;
    final winner = match.winnerId?.trim() ?? '';
    if (winner.isEmpty) return false;
    return match.sideOfTeam(id) != null;
  }).toList()
    ..sort(compareMatchesChronologicallyDesc);

  final recent = eligible.take(limit).toList();
  final results =
      recent.map((match) => match.athleteTeamWon(id)).toList(growable: false);

  return results.reversed.toList(growable: false);
}

/// Forma no Rei/Rainha da Praia: as duplas mudam a cada rodada, então cada
/// linha é de um atleta do jogo, com você primeiro. [names] mapeia a equipe solo
/// para o nome de exibição.
List<MatchDetailFormRow> buildKobFormRows({
  required TournamentMatch match,
  required String myTeamId,
  required List<TournamentMatch> athletesMatches,
  required Map<String, String> names,
}) {
  final info = match.kob;
  if (info == null) return const [];
  final others = [
    if (info.partnerOf(myTeamId) case final partner?) partner,
    ...info.opponentsOf(myTeamId),
  ];

  MatchDetailFormRow rowOf(String teamId, String label) => MatchDetailFormRow(
        label: label,
        results: recentFormResultsForTeam(
          matches: athletesMatches,
          teamId: teamId,
          excludeMatchId: match.id,
        ),
      );

  return [
    rowOf(myTeamId, 'Você'),
    for (final id in others)
      if (names[id] case final name?) rowOf(id, name),
  ].where((row) => row.results.isNotEmpty).toList();
}

List<MatchDetailFormRow> buildMatchDetailFormRows({
  required List<TournamentMatch> ourTeamMatches,
  required List<TournamentMatch> opponentTeamMatches,
  required String ourTeamId,
  required String opponentTeamId,
  required String excludeMatchId,
  required String ourLabel,
  required String opponentLabel,
  int limit = kMatchDetailFormWindow,
}) {
  final rows = <MatchDetailFormRow>[];

  final ourResults = recentFormResultsForTeam(
    matches: ourTeamMatches,
    teamId: ourTeamId,
    excludeMatchId: excludeMatchId,
    limit: limit,
  );
  if (ourResults.isNotEmpty) {
    rows.add(MatchDetailFormRow(label: ourLabel, results: ourResults));
  }

  final opponentResults = recentFormResultsForTeam(
    matches: opponentTeamMatches,
    teamId: opponentTeamId,
    excludeMatchId: excludeMatchId,
    limit: limit,
  );
  if (opponentResults.isNotEmpty) {
    rows.add(
      MatchDetailFormRow(label: opponentLabel, results: opponentResults),
    );
  }

  return rows;
}
