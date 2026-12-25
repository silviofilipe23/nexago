/// As páginas do palco: placar (ao vivo, encerrada) ou relógio (a jogar).
library;

import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_game.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_lineup.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_score.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_speech.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_words.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_display.dart';

const _maxPercent = 100;

List<ScoreboardStagePage> buildScoreboardStagePages(
  ScoreboardLineup lineup, {
  required String todayKey,
  required Set<String> followedMatchIds,
  required Map<String, double> winProbabilityA,
}) => [
  for (final game in lineup.pages)
    _page(
      game,
      lineup,
      todayKey: todayKey,
      follow: scoreboardFollowOf(game, followedMatchIds),
      chance: scoreboardChanceOf(game, winProbabilityA),
    ),
];

/// "Em quadra agora", "Próximo a entrar em quadra" ou, com tudo jogado,
/// "Último jogo".
String scoreboardStageSemantics(ScoreboardLineup lineup) {
  if (lineup.live.isNotEmpty) return 'Em quadra agora';
  return lineup.onStage.first.isToPlay
      ? 'Próximo a entrar em quadra'
      : 'Último jogo';
}

/// Chance de cada lado, só em partida agendada e com o dado calculado.
ScoreboardChance? scoreboardChanceOf(
  ScoreboardGame game,
  Map<String, double> winProbabilityA,
) {
  final probability = winProbabilityA[game.id];
  if (!game.isScheduled || probability == null || !probability.isFinite) {
    return null;
  }
  final percentA = (probability * _maxPercent).round().clamp(0, _maxPercent);
  return ScoreboardChance(percentA: percentA, percentB: _maxPercent - percentA);
}

ScoreboardStagePage _page(
  ScoreboardGame game,
  ScoreboardLineup lineup, {
  required String todayKey,
  required ScoreboardFollow? follow,
  required ScoreboardChance? chance,
}) {
  final hasScore = game.isLive || game.isDone;
  final score = hasScore ? ScoreboardScore(game) : null;
  final time = game.match.scheduleTime;
  final (statusLabel, statusTone) = _status(game, lineup);
  return ScoreboardStagePage(
    matchId: game.id,
    state: game.state,
    kind: hasScore ? ScoreboardStageKind.score : ScoreboardStageKind.clock,
    courtLabel: game.courtLabel.isEmpty ? scoreboardNoCourt : game.courtLabel,
    gameLabel: game.hasNumber ? 'Jogo ${game.match.matchNumber}' : '',
    statusLabel: statusLabel,
    statusTone: statusTone,
    phaseLabel: '${game.phaseLabel}, ${_formatLabel(game, score)}',
    sideA: _side(game, score, isSideA: true),
    sideB: _side(game, score, isSideA: false),
    shortLabel: _shortLabel(game),
    semanticsLabel: scoreboardSpeech(game, todayKey: todayKey),
    isGold: game.isFinal && hasScore,
    isPinned: game == lineup.pinned,
    infoLine: score == null ? '' : _infoLine(game, score, lineup),
    clockCaption: hasScore ? '' : _clockCaption(time, game, todayKey),
    clockTime: hasScore ? '' : scoreboardTime(time),
    chance: chance,
    follow: follow,
  );
}

(String, ScoreboardStatusTone) _status(
  ScoreboardGame game,
  ScoreboardLineup lineup,
) {
  switch (game.state) {
    case ScoreboardMatchState.live:
      final startedAt = game.match.matchStartedAt;
      return (
        startedAt == null
            ? 'Ao vivo'
            : 'Ao vivo desde ${scoreboardTime(startedAt)}',
        ScoreboardStatusTone.live,
      );
    case ScoreboardMatchState.done:
      return ('Encerrado', ScoreboardStatusTone.quiet);
    case ScoreboardMatchState.canceled:
      return ('Cancelado', ScoreboardStatusTone.quiet);
    case ScoreboardMatchState.pending:
      return ('A definir', ScoreboardStatusTone.quiet);
    case ScoreboardMatchState.scheduled:
      return (
        scoreboardScheduledStatus(game, lineup),
        game.isMine ? ScoreboardStatusTone.mine : ScoreboardStatusTone.quiet,
      );
  }
}

/// "Chamado para a quadra", "Seu próximo jogo", "Seu jogo" ou "Agendado".
String scoreboardScheduledStatus(ScoreboardGame game, ScoreboardLineup lineup) {
  if (game.match.isOnCourt) return 'Chamado para a quadra';
  if (!game.isMine) return 'Agendado';
  return game == lineup.myNext ? scoreboardMyNextLabel(lineup) : 'Seu jogo';
}

/// É o primeiro só enquanto o atleta não jogou nem está jogando.
String scoreboardMyNextLabel(ScoreboardLineup lineup) =>
    lineup.games.any((g) => g.isMine && (g.isDone || g.isLive))
    ? 'Seu próximo jogo'
    : 'Seu primeiro jogo';

String _formatLabel(ScoreboardGame game, ScoreboardScore? score) {
  if (!game.hasManySets) return 'set único';
  final currentSet = score?.currentSetLabel ?? '';
  return currentSet.isNotEmpty
      ? currentSet
      : 'melhor de ${matchBestOf(game.match)}';
}

ScoreboardStageSide _side(
  ScoreboardGame game,
  ScoreboardScore? score, {
  required bool isSideA,
}) {
  final match = game.match;
  final sideId = (isSideA ? match.teamAId : match.teamBId).trim();
  final setsWon = score?.setsWon;
  return ScoreboardStageSide(
    name: game.team(isSideA: isSideA).displayName,
    score: score?.headlineOf(isSideA: isSideA) ?? '',
    isMine: game.isMySide(isSideA: isSideA),
    isServing:
        game.isLive &&
        sideId.isNotEmpty &&
        match.servingTeamId.trim() == sideId,
    isDimmed: score?.isLoser(isSideA: isSideA) ?? false,
    setsLabel: game.isLive && game.hasManySets && setsWon != null
        ? scoreboardCount(isSideA ? setsWon.a : setsWon.b, 'set', 'sets')
        : '',
  );
}

String _infoLine(
  ScoreboardGame game,
  ScoreboardScore score,
  ScoreboardLineup lineup,
) {
  final sets = score.setsLine;
  return sets.isEmpty && game.isLive ? _nextOnCourt(game, lineup) : sets;
}

/// O que vem depois na mesma quadra, no mesmo dia.
String _nextOnCourt(ScoreboardGame game, ScoreboardLineup lineup) {
  final next = lineup.games
      .where(
        (g) =>
            g.isScheduled &&
            g.dayKey != null &&
            g.dayKey == game.dayKey &&
            g.isSameCourtAs(game),
      )
      .firstOrNull;
  if (next == null) return '';
  final what = next.hasNumber
      ? next.gameLabel
      : 'jogo das ${scoreboardTime(next.match.scheduleTime)}';
  return 'Depois, nesta quadra: $what${next.isMine ? ', o seu' : ''}';
}

String _clockCaption(DateTime? time, ScoreboardGame game, String todayKey) {
  if (time == null) return 'Horário a definir';
  return game.dayKey == todayKey
      ? 'Previsto para hoje'
      : 'Previsto para ${scoreboardLongDay(time)}';
}

/// "jogo 10, Quadra 2", para caber em "Ir para o …".
String _shortLabel(ScoreboardGame game) {
  if (!game.hasNumber) {
    return game.courtLabel.isEmpty
        ? 'outro jogo'
        : 'jogo da ${game.courtLabel}';
  }
  return [
    game.gameLabel,
    if (game.courtLabel.isNotEmpty) game.courtLabel,
  ].join(', ');
}
