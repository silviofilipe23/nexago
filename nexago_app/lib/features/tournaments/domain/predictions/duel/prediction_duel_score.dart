import 'package:flutter/foundation.dart';

import '../../podium/podium_match_reading.dart';
import '../../tournament_match.dart';
import '../../tournament_match_display.dart';
import 'prediction_duel_view.dart';

/// O placar de um jogo ao vivo: sets fechados e o set em curso.
@immutable
class PredictionDuelScore {
  const PredictionDuelScore({
    required this.sets,
    required this.points,
    required this.setNumber,
  });

  final ({int a, int b}) sets;

  /// Pontos do set em curso; em esporte de games, os games dele.
  final ({int a, int b}) points;
  final int setNumber;

  int setsOf(PredictionDuelSide side) => _of(sets, side);
  int pointsOf(PredictionDuelSide side) => _of(points, side);

  /// Manda quem tem mais sets; empatados, o set em curso.
  PredictionDuelLead leadOf(PredictionDuelSide side) {
    final bySets = sets.a - sets.b;
    final ahead = bySets != 0 ? bySets : points.a - points.b;
    final mine = side == PredictionDuelSide.a ? ahead : -ahead;
    if (mine == 0) return PredictionDuelLead.level;
    return mine > 0 ? PredictionDuelLead.ahead : PredictionDuelLead.behind;
  }

  static int _of(({int a, int b}) score, PredictionDuelSide side) =>
      side == PredictionDuelSide.a ? score.a : score.b;
}

/// Lê os dois escritores do placar: a mesa, ponto a ponto (`sets`), e o
/// agregado (`liveScore`).
PredictionDuelScore duelScoreOf(TournamentMatch match) {
  final closed = matchClosedDisplaySets(match);
  final sets = _setsWon(match, closed);
  final live = matchLiveCurrentSet(match);
  if (live != null) {
    return PredictionDuelScore(
      sets: sets,
      // No super tie-break o set fica 0-0; os pontos estão no game.
      points: live.superTiebreak ? match.currentGame : (a: live.a, b: live.b),
      setNumber: live.setNumber,
    );
  }
  final setsToWin = matchBestOf(match) ~/ 2 + 1;
  final isOver = sets.a >= setsToWin || sets.b >= setsToWin;
  // Jogo decidido na quadra que a mesa ainda não encerrou: fica o último set,
  // e não um "4º set" que não existe.
  if (isOver && closed.isNotEmpty) {
    return PredictionDuelScore(
      sets: sets,
      points: closed.last,
      setNumber: closed.length,
    );
  }
  return PredictionDuelScore(
    sets: sets,
    points: (a: 0, b: 0),
    setNumber: closed.length + 1,
  );
}

({int a, int b}) _setsWon(
  TournamentMatch match,
  List<({int a, int b})> closed,
) {
  final live = match.liveScore;
  if (setsForMatch(match).isEmpty && live != null) {
    return (a: live.setsA, b: live.setsB);
  }
  return (
    a: closed.where((set) => set.a > set.b).length,
    b: closed.where((set) => set.b > set.a).length,
  );
}

/// "2 a 0", com o vencedor primeiro, ou "W.O.". Vazio sem placar, ou quando o
/// placar lançado não bate com o vencedor (desistência).
String duelFinalScoreOf(TournamentMatch match, PredictionDuelSide winner) {
  if (isWalkover(match)) return 'W.O.';
  final sets = setsWonOf(match);
  if (sets == null) return '';
  final (won, lost) = winner == PredictionDuelSide.a
      ? (sets.a, sets.b)
      : (sets.b, sets.a);
  return won > lost ? '$won a $lost' : '';
}
