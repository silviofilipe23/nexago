/// A faixa de cartões: o palco recolhido, com a folha no alto.
library;

import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_game.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_lineup.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_score.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_speech.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_stage_pages.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_words.dart';

List<ScoreboardStripCard> buildScoreboardStrip(
  ScoreboardLineup lineup, {
  required String todayKey,
}) {
  if (lineup.live.isEmpty) {
    return [_quietCard(lineup.onStage.first, lineup, todayKey)];
  }
  final isTight = lineup.live.length > 1;
  return [
    for (final game in lineup.live)
      _liveCard(game, isTight: isTight, todayKey: todayKey),
  ];
}

ScoreboardStripCard _liveCard(
  ScoreboardGame game, {
  required bool isTight,
  required String todayKey,
}) {
  final score = ScoreboardScore(game);
  return ScoreboardStripCard(
    matchId: game.id,
    caption: [
      game.placeLabel,
      if (game.isFinal) game.phaseLabel.toLowerCase(),
      if (game.isFinal && game.hasManySets) score.currentSetLabel,
    ].join(', '),
    lines: [
      _liveLine(game, score, isSideA: true, isTight: isTight),
      _liveLine(game, score, isSideA: false, isTight: isTight),
    ],
    isLive: true,
    tone: game.isFinal ? ScoreboardStripTone.gold : ScoreboardStripTone.neutral,
    isWide: game.hasManySets,
    semanticsLabel: _semantics(game, todayKey),
  );
}

ScoreboardStripLine _liveLine(
  ScoreboardGame game,
  ScoreboardScore score, {
  required bool isSideA,
  required bool isTight,
}) {
  final team = game.team(isSideA: isSideA);
  return ScoreboardStripLine(
    label: isTight ? scoreboardShortName(team) : team.displayName,
    score: score.headlineOf(isSideA: isSideA),
    sets: game.hasManySets
        ? score.partials.map((s) => isSideA ? s.a : s.b).join(' ')
        : '',
  );
}

/// Nada em quadra: um cartão só, com o primeiro do palco.
ScoreboardStripCard _quietCard(
  ScoreboardGame game,
  ScoreboardLineup lineup,
  String todayKey,
) {
  final result = game.isDone ? ScoreboardScore(game).spoken : '';
  return ScoreboardStripCard(
    matchId: game.id,
    caption: _quietCaption(game, lineup, todayKey),
    lines: [
      ScoreboardStripLine(
        label:
            '${game.card.teamA.displayName} x ${game.card.teamB.displayName}',
      ),
      ScoreboardStripLine(
        label: [game.placeLabel, if (result.isNotEmpty) result].join(', '),
      ),
    ],
    tone: _quietTone(game),
    semanticsLabel: _semantics(game, todayKey),
  );
}

ScoreboardStripTone _quietTone(ScoreboardGame game) {
  if (game.isDone && game.isFinal) return ScoreboardStripTone.gold;
  return game.isToPlay && game.isMine
      ? ScoreboardStripTone.mine
      : ScoreboardStripTone.neutral;
}

/// "Seu primeiro jogo, previsto 09:00", "Último jogo, encerrado".
String _quietCaption(
  ScoreboardGame game,
  ScoreboardLineup lineup,
  String todayKey,
) {
  if (game.isDone) return 'Último jogo, encerrado';
  if (!game.isToPlay) return 'Jogo cancelado';
  final who = game == lineup.myNext
      ? scoreboardMyNextLabel(lineup)
      : game.isMine
      ? 'Seu jogo'
      : lineup.games.any((g) => g.isDone)
      ? 'Próximo jogo'
      : 'Primeiro jogo';
  return '$who, ${_quietWhen(game, todayKey)}';
}

String _quietWhen(ScoreboardGame game, String todayKey) {
  if (game.isScheduled && game.match.isOnCourt) return 'chamado para a quadra';
  final time = game.match.scheduleTime;
  if (time == null) return 'horário a definir';
  final day = game.dayKey == todayKey ? '' : '${scoreboardShortDay(time)} ';
  return 'previsto $day${scoreboardTime(time)}';
}

String _semantics(ScoreboardGame game, String todayKey) =>
    '${backToStagePrefix(game)}${scoreboardSpeech(game, todayKey: todayKey)}';
