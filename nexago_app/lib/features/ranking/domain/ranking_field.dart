import 'ranking_list_models.dart';
import 'ranking_story.dart' show rankingTeamUnit;

/// Abaixo disto o percentual engana: num ranking de 8, o 1º já seria "top 13%".
const rankingTopPercentMinTotal = 20;

/// Da metade para baixo "top 80%" não informa nada de bom nem de útil.
const rankingTopPercentMax = 50;

/// Em que faixa do ranking está a posição [rank] entre [total]: 14º de 248 é
/// top 6. Arredonda para cima, para nunca prometer uma faixa melhor que a
/// real. `null` quando não cabe mostrar.
int? rankingTopPercent({required int rank, required int total}) {
  if (total < rankingTopPercentMinTotal) return null;
  if (rank < 1 || rank > total) return null;
  // Conta inteira: em double, 7% de 100 viraria 8.
  final percent = (rank * 100 + total - 1) ~/ total;
  return percent > rankingTopPercentMax ? null : percent;
}

/// Quantos estão no recorte: "248 atletas", "1 dupla", "31 equipes".
String rankingFieldLabel({
  required RankingPageFilter filter,
  required List<RankingListEntry> entries,
}) {
  final unit = filter.mode == RankingListMode.teams
      ? rankingTeamUnit(filter.format, entries)
      : 'atletas';
  final total = entries.length;
  // Todas as unidades fazem plural em "s".
  return '$total ${total == 1 ? unit.substring(0, unit.length - 1) : unit}';
}
