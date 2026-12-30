import '../tournament_match.dart';
import '../tournament_match_sequence_logic.dart';

/// O jogo de [teamId] que vem agora nesta categoria: o que está em quadra ou o
/// primeiro ainda por jogar.
({TournamentMatch match, bool isFirst})? credentialNextMatch(
  List<TournamentMatch> matches, {
  required String categoryId,
  required String categoryName,
  required String teamId,
}) {
  if (teamId.trim().isEmpty) return null;
  final mine = [
    for (final match in matches)
      if (_isInCategory(match, categoryId, categoryName) &&
          !match.isCanceled &&
          _plays(match, teamId))
        match,
  ]..sort(compareMatchSequence);
  final index = currentMatchSequenceIndex(mine);
  if (index == null) return null;
  return (match: mine[index], isFirst: !mine.any((m) => m.isCompleted));
}

/// Partida antiga guarda o nome da categoria no lugar do id.
bool _isInCategory(TournamentMatch match, String id, String name) {
  final category = match.categoryId.trim();
  return category.isNotEmpty && (category == id || category == name.trim());
}

bool _plays(TournamentMatch match, String teamId) =>
    match.sideOfTeam(teamId) != null ||
    match.kocTeamIds.contains(teamId.trim());
