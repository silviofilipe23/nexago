import '../tournament_match.dart';
import '../tournament_match_display.dart';
import '../tournament_match_status.dart';

/// Um set na lista do placar ao vivo, na ótica do atleta.
class FocusLiveSet {
  const FocusLiveSet({
    required this.mine,
    required this.theirs,
    required this.inProgress,
  });

  final int mine;
  final int theirs;
  final bool inProgress;
}

/// O placar da partida do atleta em quadra, sempre com ele em cima.
class FocusLiveBoard {
  const FocusLiveBoard({
    required this.setNumber,
    required this.superTiebreak,
    required this.mySets,
    required this.theirSets,
    required this.myPoints,
    required this.theirPoints,
    required this.myGames,
    required this.theirGames,
    required this.iServe,
    required this.sets,
  });

  final int setNumber;
  final bool superTiebreak;
  final int mySets;
  final int theirSets;

  /// O número grande: pontos do set, ou o ponto do game ("40", "AD") nos
  /// esportes de games. `null` entre um set e outro.
  final String? myPoints;
  final String? theirPoints;

  /// Games do set em andamento; `null` nos esportes de pontos corridos.
  final int? myGames;
  final int? theirGames;

  /// Quem saca; `null` quando a mesa não declarou.
  final bool? iServe;
  final List<FocusLiveSet> sets;

  /// "1–0 · 2º set 14-11", na mesma ordem da tela (o atleta primeiro). É o
  /// texto que o leitor de tela lê, passado por `spokenScoreLine`.
  String get line {
    final head = '$mySets–$theirSets';
    if (myPoints == null || theirPoints == null) return head;
    if (superTiebreak) return '$head · super tie-break $myPoints-$theirPoints';
    if (myGames != null) {
      return '$head · ${setNumber}º set $myGames-$theirGames · '
          '$myPoints-$theirPoints';
    }
    return '$head · ${setNumber}º set $myPoints-$theirPoints';
  }
}

/// `null` fora do ao vivo. [iAmA] diz de que lado o atleta está: quem chama já
/// resolveu isso por `matchSideOfAnyTeam`.
FocusLiveBoard? focusLiveBoardOf(TournamentMatch m, {required bool iAmA}) {
  if (!TournamentMatchStatus.isInProgress(m.status)) return null;

  (T, T) mine<T>(T a, T b) => iAmA ? (a, b) : (b, a);

  var setsA = 0;
  var setsB = 0;
  for (final s in matchClosedSets(m)) {
    if (s.a > s.b) {
      setsA++;
    } else if (s.b > s.a) {
      setsB++;
    }
  }
  final live = m.liveScore;
  // Placar agregado, sem os sets um a um: a contagem vem pronta dele.
  if (live != null && setsForMatch(m).isEmpty) {
    setsA = live.setsA;
    setsB = live.setsB;
  }

  final current = matchLiveCurrentSet(m);
  final game = current?.game;
  final (mySets, theirSets) = mine(setsA, setsB);
  final (String? myPoints, String? theirPoints) = current == null
      ? (null, null)
      : game != null
      ? mine(game.a, game.b)
      : mine('${current.a}', '${current.b}');
  final showsGames = game != null && !(current?.superTiebreak ?? false);
  final (int? myGames, int? theirGames) = showsGames
      ? mine(current!.a, current.b)
      : (null, null);

  final server = m.servingTeamId.trim();
  final bool? serverIsA = server.isEmpty
      ? null
      : server == m.teamAId.trim()
      ? true
      : server == m.teamBId.trim()
      ? false
      : null;

  return FocusLiveBoard(
    setNumber: current?.setNumber ?? setsA + setsB + 1,
    superTiebreak: current?.superTiebreak ?? false,
    mySets: mySets,
    theirSets: theirSets,
    myPoints: myPoints,
    theirPoints: theirPoints,
    myGames: myGames,
    theirGames: theirGames,
    iServe: serverIsA == null ? null : serverIsA == iAmA,
    sets: [
      for (final s in matchDisplaySets(m))
        FocusLiveSet(
          mine: iAmA ? s.a : s.b,
          theirs: iAmA ? s.b : s.a,
          inProgress: s.inProgress,
        ),
    ],
  );
}
