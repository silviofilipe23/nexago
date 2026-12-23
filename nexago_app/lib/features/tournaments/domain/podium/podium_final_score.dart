import '../tournament_match.dart';
import '../tournament_match_display.dart';
import 'podium_match_reading.dart';
import 'podium_teams.dart';
import 'tournament_podium_view.dart';

/// O placar da final, vencedor em cima. `null` quando não há o que mostrar:
/// final sem dois lados, sem vencedor, por W.O. ou sem placar lançado.
///
/// Melhor de 3: o total são os sets e as parciais vêm set a set. Set único: o
/// total são os pontos (ou games), sem parciais. "1 × 0" esconderia o jogo e a
/// parcial repetiria o total.
PodiumFinalScoreView? buildPodiumFinalScore(
  TournamentMatch? match,
  PodiumTeams teams,
) {
  if (match == null || !match.isCompleted || !match.isDuel) return null;
  if (match.isKingOfBeach || isWalkover(match)) return null;
  final teamAWon = matchTeamAWon(match);
  final won = setsWonOf(match);
  if (teamAWon == null || won == null) return null;

  final sets = playedDisplaySets(match);
  final isSingleSet = sets.length == 1;

  PodiumFinalSideView sideView({required bool isTeamA}) {
    final mine = [for (final s in sets) isTeamA ? s.a : s.b];
    final theirs = [for (final s in sets) isTeamA ? s.b : s.a];
    return PodiumFinalSideView(
      name: teams.of(isTeamA ? match.teamAId : match.teamBId).fullName,
      total: '${isSingleSet ? mine.single : (isTeamA ? won.a : won.b)}',
      partials: [
        if (!isSingleSet)
          for (final (i, points) in mine.indexed)
            PodiumPartialView(text: '$points', won: points > theirs[i]),
      ],
    );
  }

  final winner = sideView(isTeamA: teamAWon);
  final loser = sideView(isTeamA: !teamAWon);
  return PodiumFinalScoreView(
    matchId: match.id,
    winner: winner,
    loser: loser,
    semanticLabel:
        'Placar da final: ${winner.name} ${winner.total}, '
        '${loser.name} ${loser.total}.',
  );
}
