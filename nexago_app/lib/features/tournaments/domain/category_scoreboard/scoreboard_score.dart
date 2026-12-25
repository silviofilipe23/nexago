/// O placar de uma partida do jeito que a tela mostra: número grande, sets,
/// parciais e quem venceu.
library;

import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_game.dart';
import 'package:nexago_app/features/tournaments/domain/podium/podium_match_reading.dart'
    show isWalkover, playedDisplaySets, setsWonOf;
import 'package:nexago_app/features/tournaments/domain/tournament_match_display.dart';

typedef ScoreboardPoints = ({int a, int b});

/// Encerrada sem placar lançado (W.O.).
const _noScore = '–';

/// Placar de uma partida ao vivo ou encerrada.
class ScoreboardScore {
  ScoreboardScore(this.game)
    : partials = playedDisplaySets(game.match),
      livePoints = _livePointsOf(game),
      isWonByA = game.isDone ? matchTeamAWon(game.match) : null;

  final ScoreboardGame game;

  /// Sets fechados. Ao vivo, sem o set em curso.
  final List<ScoreboardPoints> partials;

  /// Pontos do set em curso; nulo entre sets ou fora do ao vivo.
  final ScoreboardPoints? livePoints;

  /// Nulo sem vencedor.
  final bool? isWonByA;

  bool get isByWalkover => game.isDone && isWalkover(game.match);

  bool isWinner({required bool isSideA}) => isWonByA == isSideA;
  bool isLoser({required bool isSideA}) => isWonByA == !isSideA;

  /// Sets já vencidos. Não usa `setsWonCountForMatch`, que ao vivo conta o
  /// set em curso como vencido por quem está na frente.
  ScoreboardPoints get setsWon {
    final aggregate = game.match.liveScore;
    if (game.isLive && setsForMatch(game.match).isEmpty && aggregate != null) {
      return (a: aggregate.setsA, b: aggregate.setsB);
    }
    if (game.isDone) return setsWonOf(game.match) ?? (a: 0, b: 0);
    return (
      a: partials.where((s) => s.a > s.b).length,
      b: partials.where((s) => s.b > s.a).length,
    );
  }

  /// O número gigante de cada lado.
  ScoreboardPoints get headline {
    if (game.isLive) return livePoints ?? setsWon;
    return !game.hasManySets && partials.isNotEmpty ? partials.first : setsWon;
  }

  bool get _hasHeadline =>
      game.isLive || partials.isNotEmpty || setsWonOf(game.match) != null;

  String headlineOf({required bool isSideA}) {
    if (!_hasHeadline) return _noScore;
    return '${isSideA ? headline.a : headline.b}';
  }

  /// "14 a 11". Vazio sem placar.
  String get spoken => _hasHeadline ? _versus(headline) : '';

  /// "2º set"; vazio em set único. Decidida a partida e ainda não encerrada
  /// na mesa, fica no último set jogado.
  String get currentSetLabel {
    if (!game.isLive || !game.hasManySets) return '';
    final won = setsWon;
    final closed = won.a + won.b;
    final needed = matchBestOf(game.match) ~/ 2 + 1;
    final isDecided = won.a >= needed || won.b >= needed;
    return '${isDecided ? closed : closed + 1}º set';
  }

  /// "Sets 1 a 0, parcial 21 a 19" ao vivo, "Sets 21 a 18, 17 a 21" depois.
  String get setsLine {
    if (isByWalkover) return 'Vitória por W.O.';
    if (!game.hasManySets) return '';
    if (game.isDone) {
      return partials.isEmpty ? '' : 'Sets ${partials.map(_versus).join(', ')}';
    }
    final won = setsWon;
    if (won.a + won.b == 0) return '';
    if (partials.isEmpty) return 'Sets ${_versus(won)}';
    final word = partials.length == 1 ? 'parcial' : 'parciais';
    return 'Sets ${_versus(won)}, $word ${partials.map(_versus).join(' e ')}';
  }

  static String _versus(ScoreboardPoints points) => '${points.a} a ${points.b}';

  static ScoreboardPoints? _livePointsOf(ScoreboardGame game) {
    final live = matchLiveSideScore(game.match, sideA: true);
    return live == null ? null : (a: live.mine, b: live.theirs);
  }
}
