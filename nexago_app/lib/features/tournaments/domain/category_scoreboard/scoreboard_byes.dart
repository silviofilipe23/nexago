/// Folgas da chave: não são jogo e não aparecem na tela.
///
/// Numa chave que não é potência de 2, o gerador grava a folga da 1ª rodada
/// como partida `Scheduled` com um lado só e já coloca quem folgou na rodada
/// seguinte (ver `category-bracket-builders.ts`). Nada a
/// encerra: sem tirá-la, ela seria para sempre um jogo "a definir".
library;

import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';

/// Ids das folgas já consumidas entre as partidas da categoria.
///
/// Mesma ideia de `_isConsumedBye` em `focus/focus_journey_logic.dart`, que
/// parte das partidas de um atleta; aqui a pergunta é sobre a chave inteira.
/// O lado vazio sozinho não basta: vaga à espera de vencedor também é assim.
/// O que prova a folga é o outro lado já estar na partida seguinte.
Set<String> scoreboardByeIds(List<TournamentMatch> matches) {
  final bracket = matches.where((m) => m.isBracketMatch).toList();
  return {
    for (final match in bracket)
      if (_isConsumedBye(match, bracket)) match.id,
  };
}

bool _isConsumedBye(TournamentMatch match, List<TournamentMatch> bracket) {
  if (match.isInProgress || match.isCompleted) return false;
  final a = _occupantOf(match.teamAId, match.teamADescription);
  final b = _occupantOf(match.teamBId, match.teamBDescription);
  final hasTeamA = match.teamAId.trim().isNotEmpty;
  final hasTeamB = match.teamBId.trim().isNotEmpty;
  // Antes de os grupos fecharem, quem folga é uma vaga ("1º Grupo A") e o
  // outro lado não tem nem equipe nem descrição.
  final solo = switch ((hasTeamA, hasTeamB)) {
    (true, true) => '',
    (true, false) => a,
    (false, true) => b,
    (false, false) => a.isEmpty || b.isEmpty ? '$a$b' : '',
  };
  if (solo.isEmpty) return false;

  final next = match.winnerAdvanceMatchNumber;
  return bracket.any(
    (other) =>
        other.id != match.id &&
        // Chave antiga não grava para onde o vencedor vai: vale qualquer
        // rodada seguinte.
        (next == null
            ? other.round > match.round
            : other.matchNumber == next) &&
        (_occupantOf(other.teamAId, other.teamADescription) == solo ||
            _occupantOf(other.teamBId, other.teamBDescription) == solo),
  );
}

/// A equipe do lado ou, sem ela, a descrição da vaga.
String _occupantOf(String teamId, String? description) {
  final id = teamId.trim();
  return id.isNotEmpty ? id : (description ?? '').trim();
}
