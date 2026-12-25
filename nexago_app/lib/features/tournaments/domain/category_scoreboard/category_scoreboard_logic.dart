/// Monta a visão Partidas (visual Placar) a partir das partidas da categoria.
///
/// Módulo puro: sem provider e com o instante de agora vindo de fora.
library;

import 'package:nexago_app/core/time/nexago_event_timezone.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_filters.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_game.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_lineup.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_sections.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_sheet_head.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_stage_pages.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_strip.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';

/// A tela inteira, ou `null` sem partidas (folga da chave não é partida).
///
/// [cards] são só as partidas da categoria. [athleteTeamIds] são as equipes do
/// atleta logado (vazio = visitante). [winProbabilityA] traz a chance do lado
/// A (0 a 1) por partida; ausente = sem dado, nada aparece. [pinnedMatchId] é
/// a partida que o atleta pôs no palco pela lista.
CategoryScoreboardView? buildCategoryScoreboardView({
  required List<TournamentMatchCardViewModel> cards,
  required Set<String> athleteTeamIds,
  required Set<String> followedMatchIds,
  required Map<String, double> winProbabilityA,
  required DateTime now,
  String filterId = ScoreboardFilterIds.all,
  String? pinnedMatchId,
}) {
  final games = readScoreboardGames(cards, athleteTeamIds);
  if (games.isEmpty) return null;

  final lineup = ScoreboardLineup.of(games, pinnedId: pinnedMatchId);
  final filters = buildScoreboardFilters(games);
  final filter = selectScoreboardFilter(filters, filterId);
  final todayKey = nexagoEventDayKey(now);

  return CategoryScoreboardView(
    stagePages: buildScoreboardStagePages(
      lineup,
      todayKey: todayKey,
      followedMatchIds: followedMatchIds,
      winProbabilityA: winProbabilityA,
    ),
    stageSemanticsLabel: scoreboardStageSemantics(lineup),
    strip: buildScoreboardStrip(lineup, todayKey: todayKey),
    head: buildScoreboardHead(lineup, filter),
    myNext: buildScoreboardMyNext(
      lineup,
      filter,
      todayKey: todayKey,
      followedMatchIds: followedMatchIds,
      winProbabilityA: winProbabilityA,
    ),
    myDay: buildScoreboardMyDay(lineup, filter, todayKey: todayKey),
    sections: ScoreboardSectionsBuilder(
      lineup: lineup,
      filter: filter,
      todayKey: todayKey,
      followedMatchIds: followedMatchIds,
    ).build(),
    filters: [
      for (final option in filters)
        ScoreboardFilterChip(
          id: option.id,
          label: option.label,
          isSelected: option.id == filter.id,
        ),
    ],
    peek: scoreboardPeekOf(lineup, todayKey),
  );
}

/// As partidas em que a chance de vitória aparece: páginas de relógio do palco
/// com os dois lados definidos e o próximo jogo do atleta.
List<TournamentMatch> scoreboardChanceCandidates({
  required List<TournamentMatchCardViewModel> cards,
  required Set<String> athleteTeamIds,
  String? pinnedMatchId,
}) {
  final games = readScoreboardGames(cards, athleteTeamIds);
  if (games.isEmpty) return const [];
  final lineup = ScoreboardLineup.of(games, pinnedId: pinnedMatchId);
  return [
    for (final game in {...lineup.pages, ?lineup.myNext})
      if (game.isScheduled) game.match,
  ];
}

/// Falso para King of the Court (não tem dois lados) e Rei/Rainha da Praia:
/// essas categorias continuam na lista antiga.
bool scoreboardSupportsCategory(List<TournamentMatchCardViewModel> cards) =>
    !cards.any((c) => c.match.isKingOfCourt || c.match.isKingOfBeach);
