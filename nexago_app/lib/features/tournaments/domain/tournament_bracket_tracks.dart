import 'tournament_match.dart';
import 'tournament_match_type.dart';
import 'tournament_matches_logic.dart';

/// As duas chaves da dupla eliminação, com o nome que a tela mostra.
///
/// O gerador grava `WB` e `LB` (`functions/src/category-bracket-builders.ts`).
/// Para o atleta são a chave principal, de quem ainda não perdeu, e a
/// repescagem, de quem perdeu uma vez — os mesmos nomes de
/// `matchTypeLabelPt` e do pódio.
enum BracketTrack {
  winners('Principal'),
  losers('Repescagem');

  const BracketTrack(this.label);

  final String label;
}

/// A chave da partida, ou `null` fora da dupla eliminação (grupos, mata-mata
/// simples, Final, 3º lugar).
BracketTrack? bracketTrackOf(TournamentMatch match) =>
    switch (TournamentMatchType.canonicalKey(match.matchType)) {
      'wb' => BracketTrack.winners,
      'lb' => BracketTrack.losers,
      _ => null,
    };

/// Dupla eliminação de verdade: há partidas nas duas chaves.
bool hasBothBracketTracks(List<TournamentMatch> bracket) {
  var winners = false;
  var losers = false;
  for (final m in bracket) {
    switch (bracketTrackOf(m)) {
      case BracketTrack.winners:
        winners = true;
      case BracketTrack.losers:
        losers = true;
      case null:
        break;
    }
    if (winners && losers) return true;
  }
  return false;
}

/// "Principal R2", "Repescagem R1": a rodada dentro da chave dela.
///
/// O número é o `round` gravado, o mesmo da árvore interativa e do pódio. Em
/// algumas plantas a repescagem pula números (1, 3, 4…); renumerar aqui faria
/// a mesma partida ter dois nomes no app.
String bracketTrackRoundLabel(TournamentMatch match) {
  final track = bracketTrackOf(match);
  if (track == null) return '';
  return match.round > 0 ? '${track.label} R${match.round}' : track.label;
}

/// As semifinais da dupla eliminação: as partidas das chaves cujo vencedor
/// vai direto para [title], a partida do título.
///
/// O gerador trabalha com SEMIFINAIS PARALELAS: a final da chave principal e a
/// final da repescagem valem vaga na Final, e os dois perdedores disputam o
/// 3º lugar. Nas plantas com cruzamento (12 e 28 a 32 duplas) as duas
/// semifinais já juntam uma dupla de cada chave.
///
/// Vazio sem as duas chaves, sem partida do título ou sem fiação gravada.
Set<String> doubleEliminationSemifinalIds(
  List<TournamentMatch> bracket,
  TournamentMatch? title,
) {
  if (title == null || title.matchNumber <= 0) return const {};
  if (!hasBothBracketTracks(bracket)) return const {};
  return {
    for (final m in bracket)
      if (bracketTrackOf(m) != null &&
          m.winnerAdvanceMatchNumber == title.matchNumber)
        m.id,
  };
}

/// Nome da fase de cada partida do mata-mata, por id.
///
/// Igual a `groupBracketMatchesByRound`, menos na dupla eliminação: as
/// rodadas saem como "Principal R2" / "Repescagem R1" em vez de "WB2" / "LB1",
/// e as duas partidas que valem vaga na Final, como "Semifinais".
Map<String, String> bracketPhaseLabels(
  List<TournamentMatch> bracket, {
  required TournamentMatch? title,
}) {
  final semifinals = doubleEliminationSemifinalIds(bracket, title);
  final labels = <String, String>{};
  for (final group in groupBracketMatchesByRound(bracket)) {
    for (final m in group.matches) {
      labels[m.id] = semifinals.contains(m.id)
          ? 'Semifinais'
          : bracketTrackOf(m) == null
              ? group.roundLabel
              : bracketTrackRoundLabel(m);
    }
  }
  return labels;
}
