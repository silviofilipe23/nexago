import '../../../core/sports/scoring_profile.dart';
import '../../../core/sports/scoring_rules.dart';
import 'ladder_group.dart';

/// Classificação do grupo, espelho do núcleo do servidor
/// (`functions/src/ladder/ladder-standings.ts` e `ladder-groups.ts`) só para
/// mostrar o que o fechamento vai aplicar. Quem decide é o servidor: ao
/// fechar, ele grava `standings`.

({int a, int b}) gamesTotal(List<ScoreSetValue> sets) {
  var a = 0;
  var b = 0;
  for (final s in sets) {
    a += s.a;
    b += s.b;
  }
  return (a: a, b: b);
}

/// `'A'`, `'B'` ou `null`. Interrompido: quem fez mais games; empate não dá
/// vitória a ninguém.
String? ladderGameWinner(LadderGame game, ScoringProfile profile) {
  if (game.sets.isEmpty) return null;
  if (game.interrupted) {
    final t = gamesTotal(game.sets);
    if (t.a == t.b) return null;
    return t.a > t.b ? 'A' : 'B';
  }
  return ScoringRules.matchWinnerSide(game.sets, profile);
}

/// Deslocamento por colocação; negativo sobe.
List<int> placeDeltas(int groupSize) => switch (groupSize) {
      4 => const [-2, -1, 1, 2],
      5 => const [-2, -1, 0, 1, 2],
      _ => List.filled(groupSize, 0),
    };

/// Quem levou W.O. desce 2 grupos; os outros ficam.
const int walkoverDelta = 2;

class LadderTally {
  const LadderTally({required this.wins, required this.balance});

  final int wins;
  final int balance;
}

Map<String, LadderTally> tallyGroup(LadderGroup group, ScoringProfile profile) {
  final wins = {for (final uid in group.athleteIds) uid: 0};
  final balance = {for (final uid in group.athleteIds) uid: 0};
  for (final game in group.games) {
    if (!game.hasScore) continue;
    final winner = ladderGameWinner(game, profile);
    final t = gamesTotal(game.sets);
    void credit(List<String> uids, bool won, int diff) {
      for (final uid in uids) {
        if (!wins.containsKey(uid)) continue;
        wins[uid] = wins[uid]! + (won ? 1 : 0);
        balance[uid] = balance[uid]! + diff;
      }
    }

    credit(game.sideA, winner == 'A', t.a - t.b);
    credit(game.sideB, winner == 'B', t.b - t.a);
  }
  return {
    for (final uid in group.athleteIds)
      uid: LadderTally(wins: wins[uid]!, balance: balance[uid]!),
  };
}

/// Grupos de atletas empatados em vitórias e saldo (`tiedClusters`).
List<List<String>> tiedClusters(LadderGroup group, ScoringProfile profile) {
  final tallies = tallyGroup(group, profile);
  final byKey = <String, List<String>>{};
  for (final uid in group.athleteIds) {
    final t = tallies[uid]!;
    byKey.putIfAbsent('${t.wins}|${t.balance}', () => []).add(uid);
  }
  return byKey.values.where((uids) => uids.length > 1).toList();
}

/// Empate do atleta que ainda dá para resolver no app: placar lançado,
/// grupo aberto e sem ordem imposta pelo organizador.
List<String>? myTieCluster(
  LadderGroup group,
  ScoringProfile profile,
  String uid,
) {
  if (group.isClosed || group.hasWalkover) return null;
  if (group.resultStatus == LadderResultStatus.none) return null;
  if (_isPermutationOf(group.manualOrder, group.athleteIds)) return null;
  for (final cluster in tiedClusters(group, profile)) {
    if (cluster.contains(uid)) return cluster;
  }
  return null;
}

enum LadderStandingSource { manual, computed, walkover, notPlayed, finalResult }

class LadderStandingRow {
  const LadderStandingRow({
    required this.uid,
    required this.place,
    required this.wins,
    required this.balance,
    required this.delta,
    this.walkover = false,
  });

  final String uid;
  final int place;
  final int wins;
  final int balance;
  final int delta;
  final bool walkover;
}

class LadderStandingsPreview {
  const LadderStandingsPreview({
    required this.source,
    required this.rows,
    this.unresolvedTies = const [],
  });

  final LadderStandingSource source;
  final List<LadderStandingRow> rows;

  /// Empatados sem desempate registrado: decide a posição de início.
  final List<List<String>> unresolvedTies;
}

bool _isPermutationOf(List<String>? candidate, List<String> of) {
  if (candidate == null || candidate.length != of.length) return false;
  final set = candidate.toSet();
  return set.length == of.length && of.every(set.contains);
}

/// Classificação que o fechamento vai aplicar: ordem manual; senão vitórias,
/// saldo, desempate registrado e a posição no início da rodada.
LadderStandingsPreview standingsPreview(
  LadderGroup group,
  ScoringProfile? profile,
) {
  final ids = group.athleteIds;
  final scores = profile == null
      ? const <String, LadderTally>{}
      : tallyGroup(group, profile);
  LadderStandingRow row(
    String uid,
    int place,
    int delta, {
    bool walkover = false,
  }) =>
      LadderStandingRow(
        uid: uid,
        place: place,
        wins: scores[uid]?.wins ?? 0,
        balance: scores[uid]?.balance ?? 0,
        delta: delta,
        walkover: walkover,
      );

  if (group.isClosed && group.standings.isNotEmpty) {
    return LadderStandingsPreview(
      source: LadderStandingSource.finalResult,
      rows: [
        for (final s in group.standings)
          row(s.uid, s.place, s.delta, walkover: s.walkover),
      ],
    );
  }
  if (group.hasWalkover) {
    return LadderStandingsPreview(
      source: LadderStandingSource.walkover,
      rows: [
        for (var i = 0; i < ids.length; i++)
          row(
            ids[i],
            i + 1,
            group.walkovers.containsKey(ids[i]) ? walkoverDelta : 0,
            walkover: group.walkovers.containsKey(ids[i]),
          ),
      ],
    );
  }
  final deltas = placeDeltas(ids.length);
  final manual = group.manualOrder;
  if (manual != null && _isPermutationOf(manual, ids)) {
    return LadderStandingsPreview(
      source: LadderStandingSource.manual,
      rows: [
        for (var i = 0; i < manual.length; i++)
          row(manual[i], i + 1, deltas[i]),
      ],
    );
  }
  if (group.resultStatus == LadderResultStatus.none || profile == null) {
    return LadderStandingsPreview(
      source: LadderStandingSource.notPlayed,
      rows: [for (var i = 0; i < ids.length; i++) row(ids[i], i + 1, 0)],
    );
  }

  int tbIndex(String uid) {
    final i = group.tiebreak.indexOf(uid);
    return i < 0 ? 1 << 30 : i;
  }

  final ordered = [...ids]..sort((x, y) {
      final sx = scores[x]!;
      final sy = scores[y]!;
      final byWins = sy.wins.compareTo(sx.wins);
      if (byWins != 0) return byWins;
      final byBalance = sy.balance.compareTo(sx.balance);
      if (byBalance != 0) return byBalance;
      final byTiebreak = tbIndex(x).compareTo(tbIndex(y));
      if (byTiebreak != 0) return byTiebreak;
      return ids.indexOf(x).compareTo(ids.indexOf(y));
    });
  final unresolved = tiedClusters(group, profile)
      .where((c) => !c.every(group.tiebreak.contains))
      .toList();
  return LadderStandingsPreview(
    source: LadderStandingSource.computed,
    rows: [
      for (var i = 0; i < ordered.length; i++)
        row(ordered[i], i + 1, deltas[i]),
    ],
    unresolvedTies: unresolved,
  );
}
