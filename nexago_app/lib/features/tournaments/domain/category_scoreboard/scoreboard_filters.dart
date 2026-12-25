/// Os filtros da doca: tudo, os do atleta e as fases da categoria.
library;

import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_game.dart';

class ScoreboardFilter {
  const ScoreboardFilter({
    required this.id,
    required this.label,
    required this.accepts,
  });

  final String id;
  final String label;
  final bool Function(ScoreboardGame game) accepts;

  bool get isAll => id == ScoreboardFilterIds.all;

  /// Fase do mata-mata: os outros jogos do dia do atleta não cabem ali.
  bool get isKnockoutPhase => id.startsWith(ScoreboardFilterIds.phasePrefix);
}

List<ScoreboardFilter> buildScoreboardFilters(List<ScoreboardGame> games) {
  final myPools = {
    for (final game in games)
      if (game.isMine && game.match.isPoolMatch) game.match.poolId.trim(),
  }..remove('');
  final hasGroups = games.any((g) => g.match.isPoolMatch);
  final phases = scoreboardKnockoutPhases(games);
  return [
    ScoreboardFilter(
      id: ScoreboardFilterIds.all,
      label: 'Tudo',
      accepts: (_) => true,
    ),
    if (games.any((g) => g.isMine))
      ScoreboardFilter(
        id: ScoreboardFilterIds.mine,
        label: 'Meus jogos',
        accepts: (game) => game.isMine,
      ),
    if (myPools.isNotEmpty)
      ScoreboardFilter(
        id: ScoreboardFilterIds.myGroup,
        label: 'Meu grupo',
        accepts: (game) =>
            game.match.isPoolMatch &&
            myPools.contains(game.match.poolId.trim()),
      ),
    if (hasGroups)
      ScoreboardFilter(
        id: ScoreboardFilterIds.groups,
        label: 'Grupos',
        accepts: (game) => game.match.isPoolMatch,
      ),
    // Uma fase só, sem grupos, seria o mesmo que "Tudo".
    if (hasGroups || phases.length > 1)
      for (final phase in phases)
        ScoreboardFilter(
          id: '${ScoreboardFilterIds.phasePrefix}$phase',
          label: phase,
          accepts: (game) =>
              game.match.isBracketMatch && game.phaseLabel == phase,
        ),
  ];
}

/// Filtro que não existe (mais) vale "Tudo".
ScoreboardFilter selectScoreboardFilter(
  List<ScoreboardFilter> filters,
  String filterId,
) => filters.firstWhere((f) => f.id == filterId, orElse: () => filters.first);
