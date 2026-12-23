/// O trilho do alto: um ponto por página.
library;

import 'league_season_facts.dart';
import 'league_season_view.dart';
import 'league_season_words.dart';

/// Ponto da liga que ainda não criou etapa.
const LeagueSeasonMark emptySeasonMark = LeagueSeasonMark(
  kind: LeagueSeasonMarkKind.upcoming,
  label: 'E1',
  caption: 'E1',
  semanticLabel: 'Etapas ainda não publicadas',
);

/// O mês da Grande Final cabe em três letras.
const int _shortMonthLength = 3;

LeagueSeasonMark buildLeagueStageMark(LeagueSeasonFacts facts, int index) {
  final stage = facts.stages[index];
  if (stage.isFinished) return _finishedMark(facts, index);
  final (kind, words) = switch (stage.phase) {
    LeagueStagePhase.live => (LeagueSeasonMarkKind.live, 'ao vivo'),
    _ when stage.acceptsRegistration => (
      LeagueSeasonMarkKind.open,
      'inscrições abertas',
    ),
    _ => (LeagueSeasonMarkKind.upcoming, 'em breve'),
  };
  return LeagueSeasonMark(
    kind: kind,
    label: 'E${stage.order}',
    caption: stage.caption,
    semanticLabel: '${stage.label}, $words',
  );
}

LeagueSeasonMark _finishedMark(LeagueSeasonFacts facts, int index) {
  final stage = facts.stages[index];
  final spoken = '${stage.label}, encerrada';
  final line = facts.viewerLine;
  if (line == null) {
    return LeagueSeasonMark(
      kind: LeagueSeasonMarkKind.done,
      caption: stage.caption,
      semanticLabel: spoken,
    );
  }
  final result = line.inStage(index)?.result;
  if (result == null) {
    final elsewhere = facts.viewerPlayedElsewhere(index);
    return LeagueSeasonMark(
      kind: LeagueSeasonMarkKind.doneMissed,
      caption: stage.caption,
      semanticLabel: elsewhere
          ? '$spoken. Você jogou por ${facts.words.another}'
          : '$spoken, sem pontos',
    );
  }
  return LeagueSeasonMark(
    kind: LeagueSeasonMarkKind.doneWithResult,
    label: leagueShortPlace(result),
    caption: stage.caption,
    semanticLabel:
        '$spoken. ${facts.words.viewer}: ${leagueSpokenPlace(result)}',
  );
}

LeagueSeasonMark buildLeagueFinalMark(LeagueSeasonFacts facts) {
  final month = facts.finalMonth;
  return LeagueSeasonMark(
    kind: LeagueSeasonMarkKind.grandFinal,
    caption: month?.substring(0, _shortMonthLength) ?? 'final',
    semanticLabel: month == null
        ? grandFinalTitle
        : '$grandFinalTitle, em $month',
  );
}
