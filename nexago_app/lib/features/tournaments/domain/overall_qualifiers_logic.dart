import 'extra_qualifiers_logic.dart';
import 'tournament_match.dart';
import 'tournament_match_status.dart';

/// Modo "melhores campanhas" do formato grupos + mata-mata
/// (`overallQualifiers` > 0): em vez de N por grupo, passam as K melhores de
/// UMA classificação geral entre todos os grupos. A colocação no grupo não
/// decide vaga — o servidor só preenche a 1ª rodada do mata-mata quando todos
/// os grupos terminam, e é ela o único sinal confiável de quem classificou.
///
/// Porte de `qualificationOf` / `knockoutTeamIdsOf` / `overallOutcomeTextOf`
/// do portal do atleta (`tournament-live.selectors.ts`).

/// O que dizer enquanto a classificação geral não fechou.
const String kOverallQualificationOpenText =
    'A vaga sai da classificação geral entre os grupos.';

/// O que dizer a quem ficou fora depois de a chave fechar.
String overallQualificationClosedText(int overallQualifiers) =>
    'Passavam as $overallQualifiers melhores campanhas entre todos os grupos.';

/// A regra, em uma frase: "8 melhores campanhas avançam.".
String overallQualifiersRuleText(int overallQualifiers) =>
    '$overallQualifiers melhores campanhas avançam.';

/// A regra de classificação da fase de grupos nos três modos — por grupo
/// (`overallQualifiers` 0, `extraQualifiers` 0) continua "Top N de cada grupo
/// avançam."; vagas extras: "2 por grupo + os 4 melhores 3ºs avançam.".
String groupQualificationRuleText({
  required int qualifiersPerGroup,
  int overallQualifiers = 0,
  int extraQualifiers = 0,
}) {
  if (overallQualifiers > 0) {
    return overallQualifiersRuleText(overallQualifiers);
  }
  if (isExtraQualifiersMode(
    qualifiersPerGroup: qualifiersPerGroup,
    extraQualifiers: extraQualifiers,
  )) {
    return extraQualifiersRuleText(
      qualifiersPerGroup: qualifiersPerGroup,
      extraQualifiers: extraQualifiers,
    );
  }
  return qualifiersPerGroup == 1
      ? 'Top 1 de cada grupo avança.'
      : 'Top $qualifiersPerGroup de cada grupo avançam.';
}

bool _isPending(TournamentMatch m) =>
    !TournamentMatchStatus.isCompleted(m.status) &&
    !TournamentMatchStatus.isCanceled(m.status);

/// Duplas já escaladas em alguma partida de mata-mata. Recebe as partidas da
/// CATEGORIA.
Set<String> knockoutTeamIdsOf(List<TournamentMatch> categoryMatches) {
  final ids = <String>{};
  for (final m in categoryMatches) {
    if (!m.isBracketMatch) continue;
    for (final id in [m.teamAId.trim(), m.teamBId.trim()]) {
      if (id.isNotEmpty) ids.add(id);
    }
  }
  return ids;
}

/// Toda vaga da 1ª rodada do mata-mata já tem dono. No modo "melhores
/// campanhas" não há folga (K é potência de 2), então rodada cheia =
/// classificados definidos.
bool knockoutFirstRoundFilled(List<TournamentMatch> categoryMatches) {
  final knockout = categoryMatches.where((m) => m.isBracketMatch).toList();
  if (knockout.isEmpty) return false;
  final firstRound =
      knockout.map((m) => m.round).reduce((a, b) => a < b ? a : b);
  return knockout.where((m) => m.round == firstRound).every(
        (m) => m.teamAId.trim().isNotEmpty && m.teamBId.trim().isNotEmpty,
      );
}

/// Situação da dupla no modo "melhores campanhas".
enum OverallQualification {
  /// Já está numa partida de mata-mata.
  qualified,

  /// O grupo dela terminou e a 1ª rodada do mata-mata fechou sem ela.
  eliminated,

  /// Ainda não dá para afirmar nada — ver [kOverallQualificationOpenText].
  open,
}

/// Classificada / eliminada / em aberto, SEM olhar a colocação no grupo.
/// Recebe as partidas da CATEGORIA (grupos + mata-mata).
OverallQualification overallQualificationOf({
  required List<TournamentMatch> categoryMatches,
  required Set<String> myTeamIds,
}) {
  if (myTeamIds.isEmpty) return OverallQualification.open;

  final inKnockout = knockoutTeamIdsOf(categoryMatches);
  if (myTeamIds.any(inKnockout.contains)) {
    return OverallQualification.qualified;
  }

  String? poolId;
  for (final m in categoryMatches) {
    if (m.poolId.trim().isEmpty) continue;
    if (myTeamIds.contains(m.teamAId) || myTeamIds.contains(m.teamBId)) {
      poolId = m.poolId;
      break;
    }
  }
  if (poolId == null) return OverallQualification.open;

  final groupOpen = categoryMatches.any(
    (m) => m.poolId == poolId && _isPending(m),
  );
  if (groupOpen || !knockoutFirstRoundFilled(categoryMatches)) {
    return OverallQualification.open;
  }
  return OverallQualification.eliminated;
}
