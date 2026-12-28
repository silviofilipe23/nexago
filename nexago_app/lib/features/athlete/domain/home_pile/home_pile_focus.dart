import 'package:flutter/foundation.dart';

import '../../../tournaments/domain/athlete_tournament_day_logic.dart';
import '../../../tournaments/domain/tournament_match.dart';
import '../../../tournaments/domain/tournament_match_card_view_model.dart';
import '../../../tournaments/domain/tournament_match_display.dart';
import '../../../tournaments/domain/tournament_matches_logic.dart';
import '../athlete_home_focus_card_logic.dart';

/// O dia de torneio do atleta, pronto para o cartão do Modo Focus.
///
/// Igualdade só pelo que o cartão desenha: o placar muda a cada ponto e não
/// aparece ali, então um ponto marcado não refaz a pilha.
@immutable
class HomePileFocus {
  const HomePileFocus({
    required this.tournamentId,
    required this.tournamentName,
    required this.mode,
    this.match,
    this.myTeam,
    this.opponent,
  });

  final String tournamentId;
  final String tournamentName;
  final HomeFocusCardMode mode;

  /// A partida da vez; `null` entre jogos ou esperando a próxima fase.
  final TournamentMatch? match;

  /// Os dois lados. `null` sem partida, sem nome conhecido ou no King of the
  /// Court (que não tem lado).
  final TournamentMatchCardTeamViewModel? myTeam;
  final TournamentMatchCardTeamViewModel? opponent;

  bool get isCalled => mode == HomeFocusCardMode.called;

  /// "Quadra 3"; vazio sem quadra definida.
  String get courtLabel {
    final match = this.match;
    return match == null ? '' : matchCourtLabelForCard(match);
  }

  List<Object?> get _drawn => [
    tournamentId,
    tournamentName,
    mode,
    match?.id,
    match?.matchNumber,
    match?.courtName,
    match?.scheduleTime,
    ..._drawnTeam(myTeam),
    ..._drawnTeam(opponent),
  ];

  @override
  bool operator ==(Object other) =>
      other is HomePileFocus && listEquals(other._drawn, _drawn);

  @override
  int get hashCode => Object.hashAll(_drawn);
}

List<Object?> _drawnTeam(TournamentMatchCardTeamViewModel? team) => [
  team?.displayName,
  for (final p in team?.players ?? const []) ...[p.initials, p.avatarUrl],
];

/// Monta o Focus com a partida já escolhida (chamada da mesa ou a próxima).
/// [cards] são os do torneio: trazem os nomes das duplas e a partida mais
/// fresca que a leitura do dia.
HomePileFocus homePileFocusOf({
  required AthleteFocusHomeTarget target,
  required TournamentMatch? match,
  required List<TournamentMatchCardViewModel> cards,
  required Set<String> myTeamIds,
}) {
  final card = match == null
      ? null
      : cards.where((c) => c.match.id == match.id).firstOrNull;
  final fresh = card?.match ?? match;
  final (mine, theirs) = _sidesOf(fresh, card, myTeamIds);
  return HomePileFocus(
    tournamentId: target.tournamentId,
    tournamentName: target.tournamentName,
    mode: homeFocusCardModeOf(fresh),
    match: fresh,
    myTeam: mine,
    opponent: theirs,
  );
}

(TournamentMatchCardTeamViewModel?, TournamentMatchCardTeamViewModel?) _sidesOf(
  TournamentMatch? match,
  TournamentMatchCardViewModel? card,
  Set<String> myTeamIds,
) {
  // King of the Court não tem lado: "vs" uma dupla só seria mentira.
  if (match == null || !match.isDuel) return (null, null);
  final a = card?.teamA ?? _describedTeam(match.teamADescription);
  final b = card?.teamB ?? _describedTeam(match.teamBDescription);
  return matchSideOfAnyTeam(match, myTeamIds) == 'A' ? (a, b) : (b, a);
}

TournamentMatchCardTeamViewModel? _describedTeam(String? description) {
  final name = description?.trim() ?? '';
  return name.isEmpty
      ? null
      : TournamentMatchCardTeamViewModel(displayName: name, players: const []);
}
