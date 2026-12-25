/// O que o leitor de tela diz de uma partida, e os textos de "Seguir".
library;

import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_game.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_score.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_words.dart';

/// "Jogo 9, Grupo A, Quadra 1, Nina e Carol contra Sol e Vivi, ao vivo, 14 a
/// 11, saque de Nina e Carol".
String scoreboardSpeech(ScoreboardGame game, {required String todayKey}) {
  final a = scoreboardSpokenName(game.card.teamA.displayName);
  final b = scoreboardSpokenName(game.card.teamB.displayName);
  return [
    if (game.hasNumber) 'Jogo ${game.match.matchNumber}',
    game.phaseLabel,
    if (game.courtLabel.isNotEmpty) game.courtLabel,
    '$a contra $b',
    ...switch (game.state) {
      ScoreboardMatchState.live => _liveSpeech(game, a, b),
      ScoreboardMatchState.done => _doneSpeech(game, a, b),
      ScoreboardMatchState.canceled => const ['cancelado'],
      ScoreboardMatchState.scheduled ||
      ScoreboardMatchState.pending => _upcomingSpeech(game, todayKey),
    },
  ].join(', ');
}

List<String> _liveSpeech(ScoreboardGame game, String a, String b) {
  final score = ScoreboardScore(game);
  final server = game.match.servingTeamId.trim();
  final setLabel = score.currentSetLabel;
  final setsLine = score.setsLine;
  return [
    'ao vivo',
    if (setLabel.isNotEmpty) setLabel,
    score.spoken,
    if (setsLine.isNotEmpty) setsLine.toLowerCase(),
    if (server.isNotEmpty && server == game.match.teamAId.trim())
      'saque de $a'
    else if (server.isNotEmpty && server == game.match.teamBId.trim())
      'saque de $b',
  ];
}

List<String> _doneSpeech(ScoreboardGame game, String a, String b) {
  final score = ScoreboardScore(game);
  final how = score.isByWalkover ? ' por W.O.' : '';
  return [
    'encerrado',
    if (score.spoken.isNotEmpty) score.spoken,
    if (score.isWonByA case final isWonByA?) 'venceu ${isWonByA ? a : b}$how',
  ];
}

List<String> _upcomingSpeech(ScoreboardGame game, String todayKey) {
  final time = game.match.scheduleTime;
  return [
    if (game.isScheduled && game.match.isOnCourt) 'chamado para a quadra',
    if (time == null)
      'horário a definir'
    else if (game.dayKey == todayKey)
      'previsto ${scoreboardTime(time)}'
    else
      'previsto para ${scoreboardLongDay(time)}, ${scoreboardTime(time)}',
  ];
}

/// "Abrir a partida 8. ", "Pôr no palco o jogo 12. ", "Voltar ao palco no
/// jogo 9. ". Sem número, a frase perde só o "jogo N".
String openMatchPrefix(ScoreboardGame game) => game.hasNumber
    ? 'Abrir a partida ${game.match.matchNumber}. '
    : 'Abrir a partida. ';

String putOnStagePrefix(ScoreboardGame game) => game.hasNumber
    ? 'Pôr no palco o ${game.gameLabel}. '
    : 'Pôr no palco este jogo. ';

String backToStagePrefix(ScoreboardGame game) => game.hasNumber
    ? 'Voltar ao palco no ${game.gameLabel}. '
    : 'Voltar ao palco neste jogo. ';

/// Nulo quando não dá para seguir a partida.
ScoreboardFollow? scoreboardFollowOf(
  ScoreboardGame game,
  Set<String> followedMatchIds,
) {
  final canFollow =
      (game.isLive || game.isScheduled) && !game.match.isKingOfBeach;
  if (!canFollow) return null;

  final isFollowing = followedMatchIds.contains(game.id);
  final target = game.hasNumber ? 'o ${game.gameLabel}' : 'este jogo';
  return ScoreboardFollow(
    isFollowing: isFollowing,
    label: isFollowing
        ? 'Placar na tela bloqueada'
        : 'Seguir na tela bloqueada',
    semanticsLabel: isFollowing
        ? 'Deixar de seguir $target'
        : 'Seguir $target, o placar vai para a tela bloqueada',
  );
}
