/// A cabeça da folha: título, régua, o bloco laranja do próximo jogo e os
/// outros jogos do atleta no dia.
library;

import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_filters.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_game.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_lineup.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_score.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_speech.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_stage_pages.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_words.dart';

const _putOnStage = 'Pôr no palco';

ScoreboardHead buildScoreboardHead(
  ScoreboardLineup lineup,
  ScoreboardFilter filter,
) {
  final (title, subtitle) = filter.isAll
      ? _headline(lineup)
      : (filter.label, _filterSubtitle(lineup, filter));
  return ScoreboardHead(
    title: title,
    subtitle: subtitle,
    ticks: [for (final game in lineup.games) _tick(game, lineup, filter)],
  );
}

(String, String) _headline(ScoreboardLineup lineup) {
  final total = lineup.games.length;
  final live = lineup.live.length;
  final remaining = lineup.games.where((g) => !g.isDone).toList();
  final done = total - remaining.length;
  if (total == 0) {
    final count = lineup.canceled.length;
    return (scoreboardCount(count, 'jogo cancelado', 'jogos cancelados'), '');
  }
  if (remaining.length == 1 && remaining.first.isFinal && live == 1) {
    return ('A final está em quadra', '$done de $total encerrados');
  }
  if (done == 0 && live == 0) {
    return ('${scoreboardCount(total, 'jogo', 'jogos')}, nenhum começou', '');
  }
  final games = total == 1 ? 'jogo encerrado' : 'jogos encerrados';
  return ('$done de $total $games', live == 0 ? '' : '$live ao vivo');
}

/// "5 jogos"; nos jogos do atleta, a campanha ("2 vitórias, 1 derrota").
String _filterSubtitle(ScoreboardLineup lineup, ScoreboardFilter filter) {
  final games = lineup.games.where(filter.accepts).toList();
  final count = scoreboardCount(games.length, 'jogo', 'jogos');
  if (filter.id != ScoreboardFilterIds.mine) return count;

  final results = [
    for (final game in games)
      if (ScoreboardScore(game).isWonByA case final isWonByA?)
        game.isMySide(isSideA: isWonByA),
  ];
  if (results.isEmpty) return count;
  final wins = results.where((isWin) => isWin).length;
  return '${scoreboardCount(wins, 'vitória', 'vitórias')}, '
      '${scoreboardCount(results.length - wins, 'derrota', 'derrotas')}';
}

ScoreboardTick _tick(
  ScoreboardGame game,
  ScoreboardLineup lineup,
  ScoreboardFilter filter,
) {
  if (!filter.accepts(game)) return ScoreboardTick.filteredOut;
  if (game.isLive) return ScoreboardTick.live;
  if (game.isDone) return ScoreboardTick.done;
  return game == lineup.myNext
      ? ScoreboardTick.mineNext
      : ScoreboardTick.upcoming;
}

/// O bloco laranja. Nulo quando não há próximo jogo fora do palco ou quando o
/// filtro o esconde.
ScoreboardMyNext? buildScoreboardMyNext(
  ScoreboardLineup lineup,
  ScoreboardFilter filter, {
  required String todayKey,
  required Set<String> followedMatchIds,
  required Map<String, double> winProbabilityA,
}) {
  final game = lineup.myNextInSheet;
  if (game == null || !filter.accepts(game)) return null;

  final time = game.match.scheduleTime;
  final chance = scoreboardChanceOf(game, winProbabilityA);
  final myChance = game.mySide == 'A' ? chance?.percentA : chance?.percentB;
  final speech = scoreboardSpeech(game, todayKey: todayKey);
  return ScoreboardMyNext(
    matchId: game.id,
    timeLabel: scoreboardTime(time),
    timeCaption: time == null
        ? 'a definir'
        : game.dayKey == todayKey
        ? 'previsto'
        : 'previsto, ${scoreboardShortDay(time)}',
    placeLabel: game.placeLabel,
    rivalLabel: game.rivalLabel,
    footLeading: _nowOnCourt(game, lineup) ?? game.phaseLabel,
    footTrailing: myChance == null ? '' : 'Chance de vitória $myChance%',
    follow: scoreboardFollowOf(game, followedMatchIds),
    semanticsLabel: 'Seu próximo jogo. $speech. $_putOnStage',
  );
}

/// "Lá agora: jogo 10, 16 a 18".
String? _nowOnCourt(ScoreboardGame game, ScoreboardLineup lineup) {
  final live = lineup.live.where((g) => g.isSameCourtAs(game)).firstOrNull;
  if (live == null) return null;
  final parts = [
    if (live.hasNumber) live.gameLabel,
    ScoreboardScore(live).spoken,
  ];
  return 'Lá agora: ${parts.join(', ')}';
}

List<ScoreboardMyDayCard> buildScoreboardMyDay(
  ScoreboardLineup lineup,
  ScoreboardFilter filter, {
  required String todayKey,
}) {
  if (filter.isKnockoutPhase) return const [];
  final mineToday = [
    for (final game in lineup.games)
      if (game.isMine && game.dayKey == todayKey) game,
  ];
  return [
    for (final game in lineup.myOthersToday(todayKey))
      ScoreboardMyDayCard(
        matchId: game.id,
        timeLabel: scoreboardTime(game.match.scheduleTime),
        ordinalLabel: 'Seu ${mineToday.indexOf(game) + 1}º jogo',
        placeLabel: game.placeLabel,
        rivalLabel: game.rivalLabel,
        semanticsLabel:
            '${scoreboardSpeech(game, todayKey: todayKey)}. $_putOnStage',
      ),
  ];
}

/// Não olha o filtro: trocar de filtro não pode mexer nos encaixes da folha.
ScoreboardPeek scoreboardPeekOf(ScoreboardLineup lineup, String todayKey) {
  if (lineup.myNextInSheet != null) return ScoreboardPeek.myNext;
  return lineup.myOthersToday(todayKey).isEmpty
      ? ScoreboardPeek.results
      : ScoreboardPeek.myDay;
}
