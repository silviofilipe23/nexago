/// A página da Grande Final.
library;

import '../discovery_spotlight_format.dart';
import '../discovery_spotlight_models.dart';
import 'league_season_dates.dart';
import 'league_season_facts.dart';
import 'league_season_scoring.dart';
import 'league_season_view.dart';
import 'league_season_words.dart';

LeagueFinalPage buildLeagueFinalPage(LeagueSeasonFacts facts) {
  final spots = facts.finalSpots;
  final lines = facts.teamLinesOf(facts.viewerCategoryId);
  final cut = leagueCutLine(lines, spots);
  return LeagueFinalPage(
    title: grandFinalTitle,
    tournamentId: facts.finalStage?.main?.id ?? '',
    subtitle: joinSpotlightParts([
      ?_whenOf(facts),
      '${facts.words.count(spots)} por categoria',
    ]),
    insideTitle: _insideTitle(facts),
    seats: [for (final line in lines.take(spots)) _seat(facts, line)],
    cutLabel: cut == null
        ? 'Vagas abertas'
        : '${facts.isSeasonOver ? 'Corte' : 'Corte hoje'}: '
              '${leaguePoints(cut.total)}',
    standing: lines.isEmpty ? null : _standing(facts, lines, cut),
    emptyMessage: lines.isEmpty
        ? 'Ninguém pontuou nesta categoria ainda.'
        : null,
  );
}

/// "20 e 21 mar", do torneio da final; sem ele, "Em março".
String? _whenOf(LeagueSeasonFacts facts) {
  final tournament = facts.finalStage?.main;
  if (tournament != null) {
    return leagueDayRange(leagueDays(tournament.startDate, tournament.endDate));
  }
  final month = facts.finalMonth;
  return month == null ? null : 'Em $month';
}

String _insideTitle(LeagueSeasonFacts facts) {
  final lead = facts.isSeasonOver ? facts.words.classified : 'Dentro hoje';
  final category = facts.viewerCategory?.name;
  return category == null ? lead : '$lead no $category';
}

LeagueFinalSeat _seat(LeagueSeasonFacts facts, LeagueSeasonLine line) {
  final name = facts.teamName(line.id, facts.words);
  return LeagueFinalSeat(
    rankLabel: '${line.rank}º',
    name: name.short,
    isViewer: line.id == facts.viewerLine?.id,
    semanticLabel: '${line.rank}º, ${name.full}',
  );
}

/// Quem olha; para quem não disputa, a última vaga (ou quem lidera, enquanto
/// sobram vagas).
LeagueFinalStanding _standing(
  LeagueSeasonFacts facts,
  List<LeagueSeasonLine> lines,
  LeagueSeasonLine? cut,
) {
  final viewer = facts.viewerLine;
  final line = viewer ?? cut ?? lines.first;
  final name = facts.teamName(line.id, facts.words);
  final points = leaguePoints(line.total);
  final zone = viewer == null
      ? null
      : leagueZoneOf(viewer, lines, facts.finalSpots);
  return LeagueFinalStanding(
    rankLabel: '${line.rank}º',
    title: '${viewer == null ? name.short : facts.words.viewer}, $points',
    note: zone == null
        ? _visitorNote(facts, hasCut: cut != null)
        : _viewerNote(facts, zone),
    tone: switch (zone) {
      null => SpotlightTone.neutral,
      LeagueZone(isInside: true) => SpotlightTone.win,
      _ => SpotlightTone.pending,
    },
    semanticLabel:
        'Ver o ranking completo. ${line.rank}º, ${name.full}, $points',
  );
}

String _visitorNote(LeagueSeasonFacts facts, {required bool hasCut}) {
  if (facts.isSeasonOver) {
    return hasCut ? 'Última vaga.' : 'Terminou na frente.';
  }
  return _withRemaining(facts, hasCut ? 'Última vaga hoje.' : 'Lidera hoje.');
}

String _viewerNote(LeagueSeasonFacts facts, LeagueZone zone) {
  final gap = zone.gap;
  if (!zone.isInside) {
    return _withRemaining(
      facts,
      gap == null || gap <= 0
          ? 'Fora, em empate de pontos com a última vaga.'
          : 'Fora por ${leaguePoints(gap)}.',
    );
  }
  if (gap == null) {
    return facts.isSeasonOver
        ? 'Dentro da Grande Final'
        : 'Dentro: ainda há vagas abertas';
  }
  return gap <= 0
      ? 'Dentro, em empate de pontos com quem está fora'
      : 'Dentro, com ${leaguePoints(gap)} de folga';
}

/// "Fora por 80 pts. Falta a Etapa 6."
String _withRemaining(LeagueSeasonFacts facts, String sentence) {
  final next = facts.nextStage;
  if (next == null) return sentence;
  final remaining = facts.remainingStages;
  return remaining == 1
      ? '$sentence Falta a ${next.label}.'
      : '$sentence Faltam $remaining etapas.';
}
