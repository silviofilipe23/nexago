import 'ranking_list_models.dart';

/// O que a última etapa fez com a posição de alguém. [movement] positivo é
/// subida; `null` quando não dá para dizer (etapa desconhecida ou [debut]).
typedef RankingStageChange = ({int? movement, int? previous, bool debut});

/// A posição antes da última etapa, no MESMO recorte: tira dos pontos de cada
/// um o que veio dela e conta quem ficava à frente. Conta "quem tem mais
/// pontos" dos dois lados (e não a ordem da lista) para empate não virar
/// "subiu 1"/"caiu 1" de mentira.
RankingStageChange rankingLastStageChange(
  RankingListEntry entry,
  List<RankingListEntry> entries,
) {
  final before = entry.pointsBeforeLastStage;
  if (before == null) return (movement: null, previous: null, debut: false);
  if (before <= 0) return (movement: null, previous: null, debut: true);
  int ahead(int Function(RankingListEntry) pointsOf, int mine) =>
      entries.where((e) => pointsOf(e) > mine).length;
  final previous =
      1 + ahead((e) => e.pointsBeforeLastStage ?? e.points, before);
  final now = 1 + ahead((e) => e.points, entry.points);
  return (movement: previous - now, previous: previous, debut: false);
}

/// A variação por extenso, para o leitor de tela; `null` sem etapa conhecida.
String? rankingStageChangeSpoken(RankingStageChange change) {
  if (change.debut) return 'estreou na última etapa';
  final movement = change.movement;
  if (movement == null) return null;
  if (movement == 0) return 'manteve a posição';
  final places = movement.abs();
  return '${movement > 0 ? 'subiu' : 'desceu'} $places '
      '${places == 1 ? 'posição' : 'posições'}';
}
