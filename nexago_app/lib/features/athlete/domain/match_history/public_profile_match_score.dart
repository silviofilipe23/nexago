import 'athlete_match_history_models.dart';

/// Placar de uma partida lido do texto do histórico, para virar colunas.
class PublicProfileMatchScore {
  const PublicProfileMatchScore._({
    required this.sets,
    required this.mine,
    required this.theirs,
  });

  /// Lê "21-19, 15-13" (sempre do lado do atleta). `null` quando o texto não é
  /// um placar em números ("W.O.", "—").
  static PublicProfileMatchScore? tryParse(String display) {
    final sets = <({int mine, int theirs})>[];
    for (final part in display.split(',')) {
      final match = _set.firstMatch(part.trim());
      if (match == null) return null;
      sets.add(
        (mine: int.parse(match.group(1)!), theirs: int.parse(match.group(2)!)),
      );
    }
    if (sets.length == 1) {
      // Set único: os pontos já são o placar.
      return PublicProfileMatchScore._(
        sets: const [],
        mine: sets.single.mine,
        theirs: sets.single.theirs,
      );
    }
    return PublicProfileMatchScore._(
      sets: sets,
      mine: sets.where((s) => s.mine > s.theirs).length,
      theirs: sets.where((s) => s.theirs > s.mine).length,
    );
  }

  static final _set = RegExp(r'^(\d+)\s*[-–]\s*(\d+)$');

  /// Os sets, com dois ou mais; vazio em set único.
  final List<({int mine, int theirs})> sets;

  /// Sets vencidos, ou os pontos quando o jogo foi de um set só.
  final int mine;
  final int theirs;
}

/// Partidas seguidas da mesma competição, da mais recente para a mais antiga.
class PublicProfileMatchGroup {
  const PublicProfileMatchGroup({required this.title, required this.matches});

  final String title;
  final List<AthleteMatchHistoryItem> matches;
}

/// Junta as partidas vizinhas da mesma competição. [matches] já vem ordenada.
List<PublicProfileMatchGroup> groupMatchesByCompetition(
  List<AthleteMatchHistoryItem> matches,
) {
  final groups = <PublicProfileMatchGroup>[];
  for (final match in matches) {
    final title = match.competitionLabel.trim();
    if (groups.isEmpty || groups.last.title != title) {
      groups.add(PublicProfileMatchGroup(title: title, matches: []));
    }
    groups.last.matches.add(match);
  }
  return groups;
}
