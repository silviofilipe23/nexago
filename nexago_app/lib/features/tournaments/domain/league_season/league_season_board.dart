/// O ranking de cada categoria (por dupla e por atleta) e a faixa recolhida.
library;

import '../discovery_spotlight_models.dart';
import '../league_ranking_models.dart';
import 'league_season_facts.dart';
import 'league_season_scoring.dart';
import 'league_season_view.dart';
import 'league_season_words.dart';

const String _emptyBoard =
    'Ninguém pontuou nesta categoria ainda. '
    'O ranking aparece depois da primeira etapa jogada.';

/// Colocação de quem não tem resultado na etapa.
const String _noPlace = '–';

/// Os pontos de quem não tem resultado numa etapa encerrada. Não diz "faltou":
/// há colocação que vale zero ponto.
const String noStagePoints = 'sem pts';

LeagueSeasonCategory buildLeagueSeasonCategory(
  LeagueSeasonFacts facts,
  DiscoveryLeagueCategory category,
) => LeagueSeasonCategory(
  id: category.id,
  name: category.name,
  isViewerCategory:
      facts.knowsViewerCategory && category.id == facts.viewerCategoryId,
  progressNote: _progressNote(facts),
  barsNote: facts.bestCount == null ? null : 'Barra vazada: descartada.',
  teamsLabel: facts.wordsOf(category.id).boardLabel,
  teams: _teamsBoard(facts, category.id),
  athletes: _athletesBoard(facts, category.id),
);

String _progressNote(LeagueSeasonFacts facts) {
  final total = facts.totalStages;
  if (total <= 0) return 'Nenhuma etapa publicada.';
  return 'Após ${facts.finishedStages} de $total '
      '${total == 1 ? 'etapa' : 'etapas'}.';
}

LeagueSeasonBoard _teamsBoard(LeagueSeasonFacts facts, String categoryId) {
  final lines = facts.teamLinesOf(categoryId);
  final spots = facts.finalSpots;
  final hasCut = leagueCutLine(lines, spots) != null;
  final maxPoints = _maxPoints(lines);
  return LeagueSeasonBoard(
    rows: [
      for (final line in lines)
        _teamRow(
          facts,
          categoryId,
          line,
          lines: lines,
          maxPoints: maxPoints,
          isOutsideCut: hasCut && line.rank > spots,
        ),
    ],
    cutAfterIndex: hasCut ? spots - 1 : null,
    cutLabel: hasCut ? 'Até aqui, Grande Final' : '',
    emptyMessage: _emptyBoard,
  );
}

LeagueSeasonRow _teamRow(
  LeagueSeasonFacts facts,
  String categoryId,
  LeagueSeasonLine line, {
  required List<LeagueSeasonLine> lines,
  required int maxPoints,
  required bool isOutsideCut,
}) {
  final words = facts.wordsOf(categoryId);
  final name = facts.teamName(line.id, words);
  final isViewer = line.id == facts.viewerLineIn(categoryId)?.id;
  final viewerName = facts.input.athleteNames[facts.input.viewerUid];
  return LeagueSeasonRow(
    id: line.id,
    rankLabel: '${line.rank}º',
    nameLines: isViewer ? name.linesWithViewer(viewerName) : name.lines,
    pointsLabel: leagueNumber(line.total),
    isViewer: isViewer,
    isOutsideCut: isOutsideCut,
    bars: _bars(facts, line, maxPoints),
    campaign: _campaign(facts, line),
    summary: _teamSummary(line, lines, facts.finalSpots),
    profileKind: LeagueSeasonProfileKind.team,
    profileLabel: words.isIndividual
        ? _athleteProfileLabel(name.full)
        : 'Perfil ${words.ofOne}',
    semanticLabel: '${line.rank}º, ${name.full}, ${leaguePoints(line.total)}',
  );
}

/// "Fez 2.220 pts. Descartou 320 da Etapa 4. 100 pts atrás do 1º."
String _teamSummary(
  LeagueSeasonLine line,
  List<LeagueSeasonLine> lines,
  int spots,
) {
  final zone = leagueZoneOf(line, lines, spots);
  return [
    ?_countedPhrase(line),
    if (zone != null) ?_distancePhrase(line, lines, zone),
  ].join(' ');
}

String? _countedPhrase(LeagueSeasonLine line) {
  if (!line.explainsTotal) return 'Fez ${leaguePoints(line.total)}.';
  final discarded = [
    for (final result in line.discarded)
      '${leagueNumber(result.points)} da ${result.stageLabel}',
  ];
  if (discarded.isNotEmpty) {
    return 'Fez ${leaguePoints(line.raw)}. '
        'Descartou ${discarded.join(' e ')}.';
  }
  return switch (line.results.length) {
    0 => null,
    1 => 'O único resultado conta.',
    final played => 'Os $played resultados contam.',
  };
}

/// Dentro da zona, a distância até quem está acima; fora, até a zona.
String? _distancePhrase(
  LeagueSeasonLine line,
  List<LeagueSeasonLine> lines,
  LeagueZone zone,
) {
  if (!zone.isInside) {
    final gap = zone.gap ?? 0;
    return gap > 0
        ? '${leaguePoints(gap)} atrás da zona da Grande Final.'
        : 'Empate em pontos com a última vaga da Grande Final.';
  }
  if (line.rank == 1) return null;
  final above = lines[line.rank - 2];
  final gap = above.total - line.total;
  return gap > 0
      ? '${leaguePoints(gap)} atrás do ${above.rank}º.'
      : 'Empate em pontos com o ${above.rank}º.';
}

// ── Por atleta ──────────────────────────────────────────────────────────────

/// Sem marca de corte: as vagas são por dupla.
LeagueSeasonBoard _athletesBoard(LeagueSeasonFacts facts, String categoryId) {
  final lines = facts.athleteLinesOf(categoryId);
  final maxPoints = _maxPoints(lines);
  return LeagueSeasonBoard(
    rows: [for (final line in lines) _athleteRow(facts, line, maxPoints)],
    emptyMessage: _emptyBoard,
  );
}

LeagueSeasonRow _athleteRow(
  LeagueSeasonFacts facts,
  LeagueSeasonLine line,
  int maxPoints,
) {
  final known = facts.input.athleteNames[line.id]?.trim() ?? '';
  final name = known.isEmpty ? unnamedAthlete : known;
  final isViewer = line.id == facts.input.viewerUid;
  return LeagueSeasonRow(
    id: line.id,
    rankLabel: '${line.rank}º',
    nameLines: [isViewer ? '$name$viewerSuffix' : name],
    pointsLabel: leagueNumber(line.total),
    isViewer: isViewer,
    bars: _bars(facts, line, maxPoints),
    campaign: _campaign(facts, line),
    summary: _countedPhrase(line) ?? '',
    profileKind: LeagueSeasonProfileKind.athlete,
    profileLabel: _athleteProfileLabel(name),
    semanticLabel: '${line.rank}º, $name, ${leaguePoints(line.total)}',
  );
}

String _athleteProfileLabel(String name) => name == unnamedAthlete
    ? 'Perfil do atleta'
    : 'Perfil de ${leagueFirstName(name)}';

// ── Barras e campanha ───────────────────────────────────────────────────────

int _maxPoints(List<LeagueSeasonLine> lines) => [
  0,
  for (final line in lines)
    for (final result in line.results) result.points,
].reduce((a, b) => a > b ? a : b);

LeagueSeasonResultKind leagueResultKind(
  LeagueStageFacts stage,
  LeagueScoredResult? result,
) {
  if (result != null) {
    return result.counts
        ? LeagueSeasonResultKind.counted
        : LeagueSeasonResultKind.discarded;
  }
  return stage.isFinished
      ? LeagueSeasonResultKind.missed
      : LeagueSeasonResultKind.pending;
}

/// 0..1 sobre o maior resultado.
double leagueFraction(LeagueScoredResult? result, int maxPoints) =>
    result == null || maxPoints <= 0
    ? 0
    : (result.points / maxPoints).clamp(0.0, 1.0);

List<LeagueSeasonBar> _bars(
  LeagueSeasonFacts facts,
  LeagueSeasonLine line,
  int maxPoints,
) => [
  for (final (i, stage) in facts.stages.indexed)
    LeagueSeasonBar(
      kind: leagueResultKind(stage, line.inStage(i)),
      fraction: leagueFraction(line.inStage(i), maxPoints),
    ),
];

List<LeagueSeasonCampaignCell> _campaign(
  LeagueSeasonFacts facts,
  LeagueSeasonLine line,
) => [
  for (final (i, stage) in facts.stages.indexed) _campaignCell(stage, line, i),
];

LeagueSeasonCampaignCell _campaignCell(
  LeagueStageFacts stage,
  LeagueSeasonLine line,
  int index,
) {
  final result = line.inStage(index);
  final kind = leagueResultKind(stage, result);
  final (points, spoken) = result == null
      ? _unplayedWords(stage)
      : (
          leagueNumber(result.points),
          [
            leagueLongPlace(result.result),
            leaguePoints(result.points),
            if (line.explainsTotal) result.counts ? 'conta' : 'descartado',
          ].join(', '),
        );
  return LeagueSeasonCampaignCell(
    kind: kind,
    caption: stage.caption,
    placeLabel: result == null ? _noPlace : leagueShortPlace(result.result),
    pointsLabel: points,
    pageIndex: index,
    semanticLabel: '${stage.label}: $spoken. Ir para a etapa',
  );
}

(String, String) _unplayedWords(LeagueStageFacts stage) {
  if (stage.isFinished) return (noStagePoints, 'sem pontos');
  if (stage.phase == LeagueStagePhase.live) return ('ao vivo', 'ao vivo');
  return stage.acceptsRegistration
      ? ('aberta', 'inscrições abertas')
      : ('em breve', 'em breve');
}

// ── A faixa recolhida ───────────────────────────────────────────────────────

LeagueSeasonStrip buildLeagueSeasonStrip(LeagueSeasonFacts facts) {
  final category = facts.viewerCategory;
  if (category == null) {
    return const LeagueSeasonStrip(
      eyebrow: 'Ranking',
      title: 'Ninguém pontuou ainda',
      semanticLabel: 'Abrir o ranking',
    );
  }
  final eyebrow = 'Ranking · ${category.name}';
  final open = 'Abrir o ranking ${category.name}';
  final lines = facts.teamLinesOf(category.id);
  final viewer = facts.viewerLine;
  final line = viewer ?? lines.firstOrNull;
  if (line == null) {
    return LeagueSeasonStrip(
      eyebrow: eyebrow,
      title: 'Ninguém pontuou ainda',
      semanticLabel: '$open. Ninguém pontuou ainda',
    );
  }
  final name = facts.teamName(line.id, facts.words);
  final points = leaguePoints(line.total);
  final zone = viewer == null
      ? null
      : leagueZoneOf(viewer, lines, facts.finalSpots);
  return LeagueSeasonStrip(
    rankLabel: '${line.rank}º',
    eyebrow: eyebrow,
    title: '${viewer == null ? name.short : 'Você'}, $points',
    status: switch (zone) {
      null => null,
      LeagueZone(isInside: true) => 'na zona da final',
      _ => 'fora da final',
    },
    statusTone: switch (zone) {
      null => SpotlightTone.neutral,
      LeagueZone(isInside: true) => SpotlightTone.win,
      _ => SpotlightTone.pending,
    },
    semanticLabel: viewer == null
        ? '$open. Líder: ${name.full}, ${line.rank}º, com $points'
        : '$open. Você está em ${line.rank}º, com $points',
  );
}
