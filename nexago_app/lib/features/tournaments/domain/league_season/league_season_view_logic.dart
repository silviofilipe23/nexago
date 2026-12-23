/// Decide tudo o que o detalhe da liga (visual Temporada) mostra.
///
/// Função pura, com o relógio na entrada. Cada peça mora num arquivo irmão
/// `league_season_*.dart`; aqui fica só a montagem.
library;

import '../discovery_spotlight_format.dart';
import '../league_detail_logic.dart';
import '../tournament_discovery_models.dart';
import '../tournament_listing_status.dart';
import 'league_season_board.dart';
import 'league_season_facts.dart';
import 'league_season_final_page.dart';
import 'league_season_input.dart';
import 'league_season_marks.dart';
import 'league_season_rules.dart';
import 'league_season_stage_pages.dart';
import 'league_season_view.dart';

LeagueSeasonView buildLeagueSeasonView(LeagueSeasonInput input) {
  final facts = LeagueSeasonFacts(input);
  final league = input.league;
  final hasStages = facts.stages.isNotEmpty;
  return LeagueSeasonView(
    leagueId: league.id,
    title: league.name,
    subtitle: joinSpotlightParts([_seasonLabel(league), facts.place]),
    sport: league.sport,
    coverUrl: league.coverUrl,
    pages: [
      if (!hasStages) emptySeasonPage,
      for (var i = 0; i < facts.stages.length; i++)
        buildLeagueStagePage(facts, i),
      if (facts.hasFinal) buildLeagueFinalPage(facts),
    ],
    marks: [
      if (!hasStages) emptySeasonMark,
      for (var i = 0; i < facts.stages.length; i++)
        buildLeagueStageMark(facts, i),
      if (facts.hasFinal) buildLeagueFinalMark(facts),
    ],
    initialPageIndex: _initialPageIndex(facts),
    categories: [
      for (final category in facts.categories)
        buildLeagueSeasonCategory(facts, category),
    ],
    viewerCategoryId: facts.viewerCategoryId,
    strip: buildLeagueSeasonStrip(facts),
    rules: buildLeagueSeasonRules(facts),
    shareText: 'Confira a liga ${league.name} no NexaGO!',
    notice: leagueListingBannerMessage(league.listingStatus),
  );
}

/// "Ago – Mar 2027". `leagueSeasonDateLabel` cai em "Temporada" quando não há
/// nada a dizer: aqui a linha some.
String? _seasonLabel(DiscoveryLeague league) {
  final label = blankToNull(league.seasonLabel);
  if (label != null) return label;
  final hasDates = league.seasonStartAt != null && league.seasonEndAt != null;
  return hasDates ? leagueSeasonDateLabel(league).replaceAll('.', '') : null;
}

int _initialPageIndex(LeagueSeasonFacts facts) {
  final stages = facts.stages;
  if (stages.isEmpty) return 0;
  final next = stages.indexWhere((stage) => !stage.isFinished);
  if (next >= 0) return next;
  return facts.hasFinal ? stages.length : stages.length - 1;
}
