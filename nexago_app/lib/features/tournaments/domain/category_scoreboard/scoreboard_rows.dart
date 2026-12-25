/// Uma linha da lista da folha.
library;

import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_game.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_score.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_speech.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_words.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_display.dart';

/// A coluna sob o número é estreita: "Quadra Central" vira "Central".
const _maxPlaceLength = 9;
final _courtPrefix = RegExp(r'^quadra\s+', caseSensitive: false);

/// Fases que não cabem na mesma coluna, na forma que a quadra usa falando.
const _shortPhases = {
  'Oitavas de final': 'Oitavas',
  'Quartas de final': 'Quartas',
  'Semifinais': 'Semi',
  'Grand Final': 'Gr. Final',
};

ScoreboardRow buildScoreboardRow(
  ScoreboardGame game, {
  required String todayKey,
  required Set<String> followedMatchIds,
}) {
  final opensDetail = !game.isLive && !game.isScheduled;
  final score = game.isLive || game.isDone ? ScoreboardScore(game) : null;
  final prefix = opensDetail ? openMatchPrefix(game) : putOnStagePrefix(game);
  final (placeLabel, placeTone) = _place(game);
  return ScoreboardRow(
    matchId: game.id,
    state: game.state,
    numberLabel: matchNumberLabelForCard(game.match),
    placeLabel: placeLabel,
    placeTone: placeTone,
    sideA: _side(game, score, isSideA: true),
    sideB: _side(game, score, isSideA: false),
    timeLabel: game.isToPlay ? scoreboardTime(game.match.scheduleTime) : '',
    timeCaption: game.isToPlay ? game.phaseLabel : '',
    timeCaptionTone: _phaseTone(game),
    follow: game.isScheduled
        ? scoreboardFollowOf(game, followedMatchIds)
        : null,
    opensDetail: opensDetail,
    semanticsLabel: '$prefix${scoreboardSpeech(game, todayKey: todayKey)}',
  );
}

(String, ScoreboardRowTone) _place(ScoreboardGame game) => switch (game.state) {
  ScoreboardMatchState.live => ('Ao vivo', ScoreboardRowTone.live),
  ScoreboardMatchState.done || ScoreboardMatchState.canceled => (
    _shortPhases[game.phaseLabel] ?? game.phaseLabel,
    _phaseTone(game),
  ),
  ScoreboardMatchState.scheduled => (
    _shortCourt(game),
    ScoreboardRowTone.strong,
  ),
  ScoreboardMatchState.pending => (_shortCourt(game), ScoreboardRowTone.muted),
};

String _shortCourt(ScoreboardGame game) {
  final court = game.courtLabel.isEmpty ? scoreboardNoCourt : game.courtLabel;
  return court.length > _maxPlaceLength
      ? court.replaceFirst(_courtPrefix, '')
      : court;
}

ScoreboardRowTone _phaseTone(ScoreboardGame game) => switch (game.phaseKind) {
  ScoreboardPhaseKind.grandFinal => ScoreboardRowTone.gold,
  ScoreboardPhaseKind.thirdPlace => ScoreboardRowTone.bronze,
  ScoreboardPhaseKind.group ||
  ScoreboardPhaseKind.knockout => ScoreboardRowTone.muted,
};

ScoreboardRowSide _side(
  ScoreboardGame game,
  ScoreboardScore? score, {
  required bool isSideA,
}) {
  final team = game.team(isSideA: isSideA);
  final teamId = isSideA ? game.match.teamAId : game.match.teamBId;
  final isMine = game.isMySide(isSideA: isSideA);
  final isWinner = score?.isWinner(isSideA: isSideA) ?? false;
  final isLoser = score?.isLoser(isSideA: isSideA) ?? false;
  return ScoreboardRowSide(
    name: _isTight(game) ? scoreboardShortName(team) : team.displayName,
    isMine: isMine,
    weight: isWinner || isMine
        ? ScoreboardNameWeight.strong
        : game.isLive || game.isScheduled
        ? ScoreboardNameWeight.regular
        : ScoreboardNameWeight.soft,
    isDimmed: isLoser || teamId.trim().isEmpty,
    cells: score == null ? const [] : _cells(score, isSideA: isSideA),
  );
}

/// Horário, sino ou três parciais disputam a largura com o nome.
bool _isTight(ScoreboardGame game) => switch (game.state) {
  ScoreboardMatchState.done => game.hasManySets,
  ScoreboardMatchState.canceled => false,
  ScoreboardMatchState.live ||
  ScoreboardMatchState.scheduled ||
  ScoreboardMatchState.pending => true,
};

List<ScoreboardRowCell> _cells(ScoreboardScore score, {required bool isSideA}) {
  final live = score.livePoints;
  return [
    for (final set in score.partials)
      ScoreboardRowCell(
        text: '${isSideA ? set.a : set.b}',
        tone: (isSideA ? set.a > set.b : set.b > set.a)
            ? ScoreboardCellTone.won
            : ScoreboardCellTone.lost,
      ),
    if (live != null)
      ScoreboardRowCell(
        text: '${isSideA ? live.a : live.b}',
        tone: ScoreboardCellTone.live,
      ),
  ];
}
