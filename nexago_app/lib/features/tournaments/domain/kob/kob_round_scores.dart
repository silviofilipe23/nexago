import '../tournament_match_display.dart';
import 'kob_phases_view.dart';
import 'kob_standings.dart';
import 'kob_words.dart';

/// A pontuação do Rei/Rainha da Praia para acompanhar: o que cada atleta fez
/// em cada rodada e a classificação geral de uma fase com mais de um grupo.
///
/// Espelho de `frontend/projects/athlete/.../kob/kob-standings-screen.ts`.
enum KobRoundScoreState { won, lost, live, rest, pending }

class KobRoundScore {
  const KobRoundScore({
    required this.round,
    required this.state,
    required this.label,
    required this.description,
  });

  final int round;
  final KobRoundScoreState state;

  /// Pontos feitos no jogo; "W.O.", "Folga" ou "–" quando não há pontos.
  final String label;

  /// Para o leitor de tela: "Rodada 1: vitória, 21 pontos".
  final String description;
}

KobRoundScore _roundScoreOf(KobRoundView round, String teamId) {
  KobRoundScore score(KobRoundScoreState state, String label, String text) =>
      KobRoundScore(
        round: round.round,
        state: state,
        label: label,
        description: 'Rodada ${round.round}: $text',
      );

  final match =
      round.matches.where((m) => m.kob!.sideOf(teamId) != null).firstOrNull;
  if (match == null) {
    return round.sitsOut.contains(teamId)
        ? score(KobRoundScoreState.rest, 'Folga', 'folga')
        : score(KobRoundScoreState.pending, '–', 'sem jogo');
  }

  final side = match.kob!.sideOf(teamId);
  final game = kobGameFromMatch(match);
  if (game != null && game.winner != null) {
    final hasWon = game.winner == side;
    final state = hasWon ? KobRoundScoreState.won : KobRoundScoreState.lost;
    final outcome = hasWon ? 'vitória' : 'derrota';
    if (game.pointsA + game.pointsB == 0) {
      return score(state, 'W.O.', '$outcome por W.O.');
    }
    final points = side == 'A' ? game.pointsA : game.pointsB;
    return score(state, '$points', '$outcome, $points pontos');
  }
  if (match.isInProgress) {
    final points = matchDisplaySets(match)
        .fold<int>(0, (sum, set) => sum + (side == 'A' ? set.a : set.b));
    return score(KobRoundScoreState.live, '$points', 'ao vivo, $points pontos');
  }
  return score(KobRoundScoreState.pending, '–', 'a jogar');
}

/// O que o atleta fez em cada rodada do grupo dele, em ordem.
List<KobRoundScore> kobRoundScoresOf(
  KobStageView stage,
  String groupId,
  String teamId,
) =>
    [
      for (final round in stage.rounds)
        if (round.groupId == groupId) _roundScoreOf(round, teamId),
    ];

/// Há jogo em andamento na fase; ele ainda não conta na tabela.
bool kobStageHasLiveMatch(KobStageView stage) =>
    stage.rounds.any((round) => round.matches.any((m) => m.isInProgress));

class KobOverallRow {
  const KobOverallRow({
    required this.row,
    required this.place,
    required this.groupPlace,
    required this.qualifying,
    required this.isMine,
  });

  final KobRow row;
  final int place;

  /// "2ª do Grupo B".
  final String groupPlace;
  final bool qualifying;
  final bool isMine;

  String get teamId => row.teamId;

  /// Os grupos podem ter tamanhos diferentes: entre eles vale a campanha por
  /// jogo.
  String get pointsPerGame => _perGame(row.points, row.played);

  String get balancePerGame {
    final text = _perGame(row.balance, row.played);
    return row.balance > 0 ? '+$text' : text;
  }

  static String _perGame(int total, int played) {
    final text = (played == 0 ? 0 : total / played).toStringAsFixed(1);
    return (text == '-0.0' ? '0.0' : text).replaceFirst('.', ',');
  }
}

/// Todos os atletas da fase na ordem da vaga: os 1ºs, depois os 2ºs…, com quem
/// passa acima da linha. Vazio com um grupo só ou antes do primeiro resultado.
List<KobOverallRow> kobOverallRows(KobStageView stage, KobWords words) {
  final entries = {
    for (final table in stage.tables)
      for (final row in table.rows) row.teamId: (table: table, row: row),
  };
  final hasQualified = entries.values.any((entry) => entry.row.qualifying);
  if (stage.tables.length < 2 || !hasQualified) return const [];

  bool isIn(String id) => entries[id]?.row.qualifying ?? false;
  final known = stage.ranking.where(entries.containsKey);
  final order = [...known.where(isIn), ...known.where((id) => !isIn(id))];
  return [
    for (final (index, id) in order.indexed)
      KobOverallRow(
        row: entries[id]!.row.row,
        place: index + 1,
        groupPlace: '${words.ordinal(entries[id]!.row.place)} do '
            'Grupo ${entries[id]!.table.groupId}',
        qualifying: isIn(id),
        isMine: entries[id]!.row.isMine,
      ),
  ];
}
