/// Tabela individual e corte do Rei/Rainha da Praia. Sempre derivados das
/// partidas, nunca acumulados: corrigir um placar muda a tabela sozinho.
///
/// Porte de `frontend/shared/king-of-beach/standings.ts` (cópia de
/// `functions/src/king-of-beach-standings.ts`, que decide de verdade quem
/// passa). `kob-cases.json` roda contra os três: mude nos três.
library;

/// Um jogo encerrado, visto só pelo que a tabela precisa.
class KobGame {
  const KobGame({
    required this.sideA,
    required this.sideB,
    required this.winner,
    required this.pointsA,
    required this.pointsB,
  });

  final List<String> sideA;
  final List<String> sideB;

  /// `'A'`, `'B'` ou `null` (sem vencedor).
  final String? winner;
  final int pointsA;
  final int pointsB;
}

class KobRow {
  const KobRow({
    required this.teamId,
    this.played = 0,
    this.wins = 0,
    this.losses = 0,
    this.points = 0,
    this.scored = 0,
    this.conceded = 0,
  });

  final String teamId;
  final int played;
  final int wins;
  final int losses;
  final int points;
  final int scored;
  final int conceded;

  int get balance => scored - conceded;

  KobRow _withGame(KobGame game, int pointsPerWin) {
    final onA = game.sideA.contains(teamId);
    if (!onA && !game.sideB.contains(teamId)) return this;
    final won = game.winner == (onA ? 'A' : 'B');
    final lost = game.winner != null && !won;
    return KobRow(
      teamId: teamId,
      played: played + 1,
      wins: wins + (won ? 1 : 0),
      losses: losses + (lost ? 1 : 0),
      points: points + (won ? pointsPerWin : 0),
      scored: scored + (onA ? game.pointsA : game.pointsB),
      conceded: conceded + (onA ? game.pointsB : game.pointsA),
    );
  }
}

class KobGroupTable {
  const KobGroupTable({
    required this.groupId,
    required this.order,
    required this.rows,
  });

  final String groupId;

  /// Ids na ordem de classificação.
  final List<String> order;

  /// Uma linha por atleta, na ordem de semeadura.
  final List<KobRow> rows;
}

/// Uma linha por atleta, na ordem de [athleteIds].
List<KobRow> tallyKobGroup(
  List<String> athleteIds,
  List<KobGame> games,
  int pointsPerWin,
) {
  return [
    for (final id in athleteIds)
      games.fold<KobRow>(
        KobRow(teamId: id),
        (row, game) => row._withGame(game, pointsPerWin),
      ),
  ];
}

/// Ordem dentro do grupo, antes da semeadura; 0 = empate em tudo.
int compareKobInGroup(KobRow a, KobRow b) {
  final criteria = [
    b.points - a.points,
    b.wins - a.wins,
    b.balance - a.balance,
    b.scored - a.scored,
    a.conceded - b.conceded,
  ];
  return criteria.firstWhere((value) => value != 0, orElse: () => 0);
}

double _perGame(int total, int played) => played == 0 ? 0 : total / played;

int _sign(double value) => value == 0 ? 0 : (value < 0 ? -1 : 1);

/// Ordem entre grupos, sempre por jogo: quem está em grupo maior joga mais.
/// Pontos por jogo ordenam igual ao aproveitamento, porque a vitória vale o
/// mesmo em toda a categoria.
int compareKobAcrossGroups(KobRow a, KobRow b) {
  final criteria = [
    _perGame(b.points, b.played) - _perGame(a.points, a.played),
    _perGame(b.balance, b.played) - _perGame(a.balance, a.played),
    _perGame(b.scored, b.played) - _perGame(a.scored, a.played),
    _perGame(a.conceded, a.played) - _perGame(b.conceded, b.played),
  ];
  return _sign(criteria.firstWhere((value) => value != 0, orElse: () => 0));
}

/// Ordenação estável: o `sort` do Dart não garante manter a ordem de entrada
/// entre iguais, e o empate aqui precisa cair sempre do mesmo lado.
List<T> _stableSorted<T>(List<T> items, int Function(T a, T b) compare) {
  final indexed = [
    for (var i = 0; i < items.length; i++) (index: i, item: items[i]),
  ];
  indexed.sort((a, b) {
    final order = compare(a.item, b.item);
    return order != 0 ? order : a.index - b.index;
  });
  return [for (final entry in indexed) entry.item];
}

List<String> rankKobGroup(List<KobRow> rows, List<String> seedOrder) {
  int seedOf(String id) {
    final index = seedOrder.indexOf(id);
    return index < 0 ? seedOrder.length : index;
  }

  final sorted = _stableSorted<KobRow>(rows, (a, b) {
    final order = compareKobInGroup(a, b);
    return order != 0 ? order : seedOf(a.teamId) - seedOf(b.teamId);
  });
  return [for (final row in sorted) row.teamId];
}

/// Grupos de 2+ itens ligados por [tied], direta ou indiretamente, na ordem de
/// entrada.
List<List<T>> _tiedComponents<T>(List<T> items, bool Function(T a, T b) tied) {
  var components = <List<T>>[];
  for (final item in items) {
    bool isLinked(List<T> component) =>
        component.any((member) => tied(member, item));
    final merged = [
      for (final component in components.where(isLinked)) ...component,
      item,
    ];
    components = [
      ...components.where((component) => !isLinked(component)),
      merged,
    ];
  }
  return [
    for (final component in components)
      if (component.length > 1) items.where(component.contains).toList(),
  ];
}

/// Empatados em todos os critérios: só a semeadura os separa.
List<List<String>> kobTiedClusters(List<KobRow> rows) {
  return [
    for (final cluster in _tiedComponents<KobRow>(
      rows,
      (a, b) => compareKobInGroup(a, b) == 0,
    ))
      [for (final row in cluster) row.teamId],
  ];
}

typedef _Contender = ({String groupId, int level, KobRow row});

List<_Contender> _contendersOf(KobGroupTable group) {
  return [
    for (var level = 0; level < group.order.length; level++)
      (
        groupId: group.groupId,
        level: level,
        row: group.rows.firstWhere(
          (row) => row.teamId == group.order[level],
          orElse: () => KobRow(teamId: group.order[level]),
        ),
      ),
  ];
}

bool _areContendersTied(_Contender a, _Contender b) {
  if (a.groupId == b.groupId) return compareKobInGroup(a.row, b.row) == 0;
  return a.level == b.level && compareKobAcrossGroups(a.row, b.row) == 0;
}

typedef KobCutResult = ({List<String> qualified, List<List<String>> cutTies});

/// Corte de uma fase: todos os 1ºs, depois todos os 2ºs…; dentro do mesmo
/// nível, a comparação entre grupos.
///
/// `cutTies` traz só os empates que atravessam a linha de corte. Empate dentro
/// do grupo e empate entre grupos se encadeiam: se A1 e A2 só se separam pela
/// semeadura e A2 empata com B2, a vaga está em aberto entre os três.
KobCutResult kobQualifiers(List<KobGroupTable> groups, int count) {
  final ranking = _stableSorted<_Contender>(
    [for (final group in groups) ..._contendersOf(group)],
    (a, b) {
      if (a.level != b.level) return a.level - b.level;
      final across = compareKobAcrossGroups(a.row, b.row);
      return across != 0 ? across : a.groupId.compareTo(b.groupId);
    },
  );
  final take = count < 0 ? 0 : count;
  final qualified = [
    for (final contender in ranking.take(take)) contender.row.teamId,
  ];
  final cutTies = [
    for (final component in _tiedComponents(ranking, _areContendersTied))
      [for (final contender in component) contender.row.teamId],
  ].where((ids) {
    return ids.any(qualified.contains) && !ids.every(qualified.contains);
  }).toList();
  return (qualified: qualified, cutTies: cutTies);
}
