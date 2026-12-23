/// O que conta para o ranking: linhas ordenadas, descartes e a zona da Grande
/// Final.
library;

import '../league_ranking_models.dart';

/// Quantos resultados entram na soma; nulo quando todos contam.
int? leagueBestCount(LeaguePointsCountingMode mode) => switch (mode) {
  LeaguePointsCountingMode.best4Of6 => 4,
  LeaguePointsCountingMode.best3Of5 => 3,
  LeaguePointsCountingMode.allStages => null,
};

/// Um resultado de etapa de uma linha.
class LeagueScoredResult {
  const LeagueScoredResult({
    required this.result,
    required this.stageIndex,
    required this.stageLabel,
    required this.counts,
  });

  final LeagueStageResult result;

  /// Posição da etapa na temporada; nulo quando a liga não tem essa etapa.
  final int? stageIndex;

  /// "Etapa 4" ou "Grande Final".
  final String stageLabel;

  /// Está entre os N melhores; sempre verdadeiro quando a soma não fecha
  /// ([LeagueSeasonLine.explainsTotal]).
  final bool counts;

  int get points => result.points;

  LeagueScoredResult asCounted() => LeagueScoredResult(
    result: result,
    stageIndex: stageIndex,
    stageLabel: stageLabel,
    counts: true,
  );
}

/// Uma linha do ranking (dupla ou atleta), já com a colocação.
class LeagueSeasonLine {
  const LeagueSeasonLine({
    required this.id,
    required this.rank,
    required this.total,
    required this.raw,
    required this.mode,
    required this.results,
    required this.explainsTotal,
  });

  final String id;

  /// 1 para quem lidera.
  final int rank;

  /// O total que veio do servidor.
  final int total;
  final int raw;
  final LeaguePointsCountingMode mode;

  /// Na ordem da temporada.
  final List<LeagueScoredResult> results;

  /// Os resultados que contam somam [total]. A escolha é refeita no app: quando
  /// não fecha com o servidor, nada na tela diz o que conta ou foi descartado.
  final bool explainsTotal;

  Iterable<LeagueScoredResult> get counted => results.where((r) => r.counts);
  Iterable<LeagueScoredResult> get discarded => results.where((r) => !r.counts);

  /// O resultado numa etapa; com dois torneios na etapa, o de mais pontos.
  LeagueScoredResult? inStage(int stageIndex) {
    LeagueScoredResult? best;
    for (final result in results) {
      if (result.stageIndex != stageIndex) continue;
      if (best == null || result.points > best.points) best = result;
    }
    return best;
  }
}

/// Uma linha antes de ordenar, igual para dupla e atleta.
typedef LeagueLineSource = ({
  String id,
  int total,
  int raw,
  LeaguePointsCountingMode mode,
  List<LeagueStageResult> results,
});

/// Etapa de um resultado: índice na temporada (nulo na Grande Final e em etapa
/// que a liga não tem), ordem e nome.
typedef LeagueResultStage = ({int? index, int order, String label});

typedef LeagueStageOfResult =
    LeagueResultStage Function(LeagueStageResult result);

/// Pontos primeiro; empate pelo id, como `buildLeagueTeamRankingRows`.
List<LeagueSeasonLine> rankLeagueLines(
  Iterable<LeagueLineSource> sources,
  LeagueStageOfResult stageOf,
) {
  final sorted = [...sources]
    ..sort((a, b) {
      final byPoints = b.total.compareTo(a.total);
      return byPoints != 0 ? byPoints : a.id.compareTo(b.id);
    });
  return [
    for (final (i, source) in sorted.indexed) _lineOf(source, i + 1, stageOf),
  ];
}

LeagueSeasonLine _lineOf(
  LeagueLineSource source,
  int rank,
  LeagueStageOfResult stageOf,
) {
  final scored = _scored(source, stageOf);
  final sum = scored
      .where((result) => result.counts)
      .fold(0, (total, result) => total + result.points);
  final explainsTotal = sum == source.total;
  return LeagueSeasonLine(
    id: source.id,
    rank: rank,
    total: source.total,
    raw: source.raw,
    mode: source.mode,
    results: explainsTotal
        ? scored
        : [for (final result in scored) result.asCounted()],
    explainsTotal: explainsTotal,
  );
}

List<LeagueScoredResult> _scored(
  LeagueLineSource source,
  LeagueStageOfResult stageOf,
) {
  final placed = [
    for (final (i, result) in source.results.indexed)
      (position: i, result: result, stage: stageOf(result)),
  ];
  int byStage(int a, int b) {
    final byOrder = placed[a].stage.order.compareTo(placed[b].stage.order);
    return byOrder != 0 ? byOrder : a.compareTo(b);
  }

  final inSeason = [for (final p in placed) p.position]..sort(byStage);
  final byPoints = [...inSeason]
    ..sort((a, b) {
      final points = placed[b].result.points.compareTo(placed[a].result.points);
      return points != 0 ? points : byStage(a, b);
    });
  final counted = byPoints
      .take(leagueBestCount(source.mode) ?? byPoints.length)
      .toSet();
  return [
    for (final position in inSeason)
      LeagueScoredResult(
        result: placed[position].result,
        stageIndex: placed[position].stage.index,
        stageLabel: placed[position].stage.label,
        counts: counted.contains(position),
      ),
  ];
}

// ── Zona da Grande Final ────────────────────────────────────────────────────

/// A última linha com vaga; nula com menos linhas que vagas.
LeagueSeasonLine? leagueCutLine(List<LeagueSeasonLine> lines, int spots) =>
    spots > 0 && lines.length >= spots ? lines[spots - 1] : null;

/// Distância até a linha de corte, sempre em pontos.
class LeagueZone {
  const LeagueZone({required this.isInside, required this.gap});

  final bool isInside;

  /// Dentro: folga sobre a primeira de fora. Fora: quanto falta para a última
  /// vaga. Nulo dentro quando não há ninguém de fora.
  final int? gap;
}

/// Nulo em liga sem Grande Final.
LeagueZone? leagueZoneOf(
  LeagueSeasonLine line,
  List<LeagueSeasonLine> lines,
  int spots,
) {
  if (spots <= 0) return null;
  final cut = leagueCutLine(lines, spots);
  if (cut == null || line.rank <= spots) {
    final firstOut = lines.elementAtOrNull(spots);
    return LeagueZone(
      isInside: true,
      gap: firstOut == null ? null : line.total - firstOut.total,
    );
  }
  return LeagueZone(isInside: false, gap: cut.total - line.total);
}
