/// Uma partida da categoria já lida: estado, fase, lado do atleta, quadra e
/// dia. O resto da tela só consulta esta leitura.
library;

import 'package:flutter/foundation.dart';

import 'package:nexago_app/core/time/nexago_event_timezone.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_byes.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_words.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_group_standings_logic.dart'
    show poolLabelForId;
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_display.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_sequence_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_matches_logic.dart';

/// As partidas já são só da categoria: nada a filtrar de novo.
const _anyCategory = '';
const _groupStage = 'Fase de grupos';

enum ScoreboardPhaseKind { group, knockout, thirdPlace, grandFinal }

@immutable
class ScoreboardGame {
  const ScoreboardGame({
    required this.card,
    required this.state,
    required this.phaseLabel,
    required this.phaseKind,
    required this.courtLabel,
    required this.mySide,
    required this.moment,
    required this.dayKey,
  });

  final TournamentMatchCardViewModel card;
  final ScoreboardMatchState state;

  /// "Grupo A", "Semifinais", "Final".
  final String phaseLabel;
  final ScoreboardPhaseKind phaseKind;

  /// "Quadra 1". Vazio sem quadra.
  final String courtLabel;

  /// Lado do atleta logado ('A' ou 'B'), nulo quando o jogo não é dele.
  final String? mySide;

  /// O instante que diz em que dia o jogo cai: previsto, começo ou fim.
  final DateTime? moment;

  /// Dia de [moment] no fuso do evento; nulo sem horário nenhum.
  final String? dayKey;

  TournamentMatch get match => card.match;
  String get id => match.id;
  bool get isMine => mySide != null;
  bool get isLive => state == ScoreboardMatchState.live;
  bool get isDone => state == ScoreboardMatchState.done;
  bool get isScheduled => state == ScoreboardMatchState.scheduled;
  bool get isToPlay => isScheduled || state == ScoreboardMatchState.pending;
  bool get isFinal => phaseKind == ScoreboardPhaseKind.grandFinal;

  /// Vale mais de um set: tem parciais e "2º set".
  bool get hasManySets => matchBestOf(match) > 1;

  /// Chave antiga não tem numeração.
  bool get hasNumber => match.matchNumber > 0;

  /// "jogo 12". Vazio sem número.
  String get gameLabel => hasNumber ? 'jogo ${match.matchNumber}' : '';

  /// "Quadra 2, jogo 11"; sem número, só a quadra.
  String get placeLabel => [
    courtLabel.isEmpty ? scoreboardNoCourt : courtLabel,
    if (hasNumber) gameLabel,
  ].join(', ');

  TournamentMatchCardTeamViewModel team({required bool isSideA}) =>
      isSideA ? card.teamA : card.teamB;

  bool isMySide({required bool isSideA}) => mySide == (isSideA ? 'A' : 'B');

  /// "contra Duda / Jô": o outro lado, na ótica do atleta.
  String get rivalLabel => 'contra ${team(isSideA: mySide != 'A').displayName}';

  bool isSameCourtAs(ScoreboardGame other) =>
      courtLabel.isNotEmpty && courtLabel == other.courtLabel;
}

/// Lê as partidas na ordem de jogo, sem as folgas da chave.
List<ScoreboardGame> readScoreboardGames(
  List<TournamentMatchCardViewModel> cards,
  Set<String> athleteTeamIds,
) {
  final matches = [for (final card in cards) card.match];
  final byeIds = scoreboardByeIds(matches);
  // Com as folgas: o rótulo da rodada sai da contagem de partidas, e quartas
  // com duas folgas continuam sendo quartas, como nos chips da chave.
  final roundLabels = _knockoutLabels(matches);
  final ordered = [...cards]
    ..sort((a, b) => compareMatchSequence(a.match, b.match));
  return [
    for (final card in ordered)
      if (!byeIds.contains(card.match.id))
        _readGame(card, athleteTeamIds, roundLabels),
  ];
}

ScoreboardGame _readGame(
  TournamentMatchCardViewModel card,
  Set<String> athleteTeamIds,
  Map<String, String> roundLabels,
) {
  final match = card.match;
  final moment = matchTimeForCard(match);
  return ScoreboardGame(
    card: card,
    state: _stateOf(match),
    phaseLabel: roundLabels[match.id] ?? _phaseLabelOf(match),
    phaseKind: _phaseKindOf(match),
    courtLabel: matchCourtLabelForCard(match),
    mySide: matchSideOfAnyTeam(match, athleteTeamIds),
    moment: moment,
    dayKey: moment == null ? null : nexagoEventDayKey(moment),
  );
}

ScoreboardMatchState _stateOf(TournamentMatch match) {
  if (match.isInProgress) return ScoreboardMatchState.live;
  if (match.isCompleted) return ScoreboardMatchState.done;
  if (match.isCanceled) return ScoreboardMatchState.canceled;
  final hasBothSides =
      match.teamAId.trim().isNotEmpty && match.teamBId.trim().isNotEmpty;
  return hasBothSides
      ? ScoreboardMatchState.scheduled
      : ScoreboardMatchState.pending;
}

/// Fases do mata-mata na ordem da chave, com o rótulo dos chips. Rodadas com
/// o mesmo rótulo contam como uma fase só.
List<String> scoreboardKnockoutPhases(List<ScoreboardGame> games) {
  final bracket = games.where((g) => g.match.isBracketMatch).toList()
    ..sort(
      (a, b) => bracketGroupSortOrder(
        a.match,
      ).compareTo(bracketGroupSortOrder(b.match)),
    );
  return {for (final game in bracket) game.phaseLabel}.toList();
}

Map<String, String> _knockoutLabels(List<TournamentMatch> matches) => {
  for (final group in groupBracketMatchesByRound(
    bracketMatchesForCategory(matches, _anyCategory),
  ))
    for (final match in group.matches) match.id: group.roundLabel,
};

String _phaseLabelOf(TournamentMatch match) {
  if (!match.isPoolMatch) return matchRoundLabel(match);
  return match.poolId.trim().isEmpty
      ? _groupStage
      : poolLabelForId(match.poolId);
}

/// Mesma regra do card de partida: numa chave de grupos ninguém é "a final".
ScoreboardPhaseKind _phaseKindOf(TournamentMatch match) {
  if (match.isPoolMatch) return ScoreboardPhaseKind.group;
  return switch (matchRoundLabel(match)) {
    'Final' || 'Grand Final' => ScoreboardPhaseKind.grandFinal,
    '3º lugar' => ScoreboardPhaseKind.thirdPlace,
    _ => ScoreboardPhaseKind.knockout,
  };
}
