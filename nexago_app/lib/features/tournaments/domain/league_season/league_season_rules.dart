/// A folha "Como pontua".
library;

import '../discovery_spotlight_format.dart';
import 'league_season_board.dart'
    show leagueFraction, leagueResultKind, noStagePoints;
import 'league_season_facts.dart';
import 'league_season_scoring.dart';
import 'league_season_view.dart';
import 'league_season_words.dart';

LeagueSeasonRules buildLeagueSeasonRules(LeagueSeasonFacts facts) {
  final league = facts.league;
  final words = facts.words;
  final best = facts.bestCount;
  final spots = facts.finalSpots;
  final example =
      facts.viewerLine ?? facts.teamLinesOf(facts.viewerCategoryId).firstOrNull;
  final month = facts.finalMonth;
  final finalists = '${words.count(spots)} de cada categoria.';
  final scoring = 'Cada etapa dá pontos pela colocação ${words.ofOne}.';
  return LeagueSeasonRules(
    title: best == null
        ? 'Todas as etapas contam'
        : 'Valem os $best melhores'
              '${facts.totalStages > 0 ? ' de ${facts.totalStages}' : ''}',
    body: best == null
        ? '$scoring Todos os resultados entram na soma.'
        : '$scoring A partir do ${best + 1}º resultado, o pior sai da conta.',
    exampleBars: example == null ? const [] : _exampleBars(facts, example),
    exampleSum: example == null ? null : _exampleSum(facts, example),
    finalTitle: facts.hasFinal ? words.firstOnesGoToFinal(spots) : null,
    finalBody: !facts.hasFinal
        ? null
        : month == null
        ? finalists
        : 'Em $month, $finalists',
    finalSpots: spots,
    regulation: blankToNull(league.description),
    organizerName: blankToNull(league.organizationName),
    organizerId: blankToNull(league.managerId),
    organizerCaption: joinSpotlightParts(['Organiza a liga', facts.place]),
  );
}

List<LeagueSeasonRuleBar> _exampleBars(
  LeagueSeasonFacts facts,
  LeagueSeasonLine line,
) {
  final maxPoints = line.results.fold(
    0,
    (max, result) => result.points > max ? result.points : max,
  );
  return [
    for (final (i, stage) in facts.stages.indexed)
      _ruleBar(stage, line.inStage(i), maxPoints),
  ];
}

LeagueSeasonRuleBar _ruleBar(
  LeagueStageFacts stage,
  LeagueScoredResult? result,
  int maxPoints,
) => LeagueSeasonRuleBar(
  kind: leagueResultKind(stage, result),
  caption: stage.caption,
  pointsLabel: result != null
      ? leagueNumber(result.points)
      : stage.isFinished
      ? noStagePoints
      : '?',
  fraction: leagueFraction(result, maxPoints),
);

/// "Você: 120 + 200 = 320 pts". Quando as parcelas não dão o total que o
/// servidor gravou, vai só o total: conta errada na tela é pior que nenhuma.
String _exampleSum(LeagueSeasonFacts facts, LeagueSeasonLine line) {
  final who = facts.viewerLine != null
      ? 'Você'
      : '${facts.teamName(line.id, facts.words).short}, '
            '${line.rank}º no ${facts.viewerCategory?.name}';
  final parts = [for (final result in line.counted) result.points];
  final total = leaguePoints(line.total);
  if (!line.explainsTotal || parts.length < 2) return '$who: $total';
  return '$who: ${parts.map(leagueNumber).join(' + ')} = $total';
}
