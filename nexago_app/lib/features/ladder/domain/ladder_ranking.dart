import 'ladder.dart';
import 'ladder_group.dart';

/// Um ranking em que o atleta logado está.
class MyLadder {
  const MyLadder({required this.ladder, required this.entry});

  final Ladder ladder;
  final LadderEntry entry;
}

/// Quem aparece na lista: ativos e convidados (antes da 1ª rodada o
/// convidado já tem posição). Excluídos e desistentes saem.
bool isListed(LadderEntry entry) =>
    entry.status == LadderEntryStatus.active ||
    entry.status == LadderEntryStatus.invited;

/// A lista da divisão: pela posição; quem ainda não tem posição (novato que
/// entra no próximo fechamento) vai no fim, por nome.
List<LadderEntry> divisionRanking(
  List<LadderEntry> entries, {
  String? category,
}) {
  final listed = entries
      .where(isListed)
      .where((e) => category == null || e.category == category)
      .toList()
    ..sort((x, y) {
      final px = x.position;
      final py = y.position;
      if (px != null && py != null) return px.compareTo(py);
      if (px != null) return -1;
      if (py != null) return 1;
      return x.name.toLowerCase().compareTo(y.name.toLowerCase());
    });
  return List.unmodifiable(listed);
}

/// Grupo atual de cada atleta na rodada (uid → número do grupo).
Map<String, int> groupIndexByUid(List<LadderGroup> groups, String divisionId) =>
    {
      for (final g in groups)
        if (g.divisionId == divisionId)
          for (final uid in g.athleteIds) uid: g.index,
    };

/// Os rankings do atleta: rodando primeiro, depois os que vão começar.
List<MyLadder> sortMyLadders(List<MyLadder> list) {
  int rank(LadderStatus s) => switch (s) {
        LadderStatus.running => 0,
        LadderStatus.draft => 1,
        LadderStatus.closed => 2,
        LadderStatus.cancelled => 3,
      };
  return List.unmodifiable([...list]..sort((x, y) {
      final byStatus = rank(x.ladder.status).compareTo(rank(y.ladder.status));
      if (byStatus != 0) return byStatus;
      return x.ladder.name.compareTo(y.ladder.name);
    }));
}

/// Linha do card no Hub: "Rodada 3 · você é o 13º" ou "Começa seg, 01/02".
String myLadderSummary(MyLadder my, {required String Function(String) day}) {
  final position = my.entry.position;
  final where =
      position == null ? 'entra no próximo fechamento' : 'você é o $positionº';
  final ladder = my.ladder;
  if (ladder.status == LadderStatus.draft) {
    final start = ladder.firstRoundStartsOn.isEmpty
        ? ''
        : 'Começa ${day(ladder.firstRoundStartsOn)} · ';
    return '$start$where';
  }
  if (ladder.status == LadderStatus.running && ladder.currentRound > 0) {
    return 'Rodada ${ladder.currentRound} · $where';
  }
  return where;
}

/// O grupo do atleta na rodada atual, entre os grupos dele.
LadderGroup? currentGroupOf(List<LadderGroup> myGroups, int currentRound) {
  for (final g in myGroups) {
    if (g.round == currentRound) return g;
  }
  return null;
}
