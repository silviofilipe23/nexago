import 'overall_qualifiers_logic.dart';
import 'tournament_group_standings_logic.dart';
import 'tournament_match.dart';
import 'tournament_match_status.dart';

/// Modo "N por grupo + os X melhores Q-ésimos" do grupos + mata-mata
/// (`extraQualifiers` = X > 0, com `overallQualifiers` 0). Q =
/// `qualifiersPerGroup` é a colocação das vagas extras: passam as colocações
/// 1…Q−1 de TODO grupo e as X melhores Q-ésimas entre os grupos — ex.: "2 por
/// grupo + os 4 melhores 3ºs" = Q 3, X 4.
///
/// A comparação entre as Q-ésimas é a do servidor (`rankQualifiersAcrossGroups`
/// em `functions/src/group-standings.ts`, portada em `rankPlaceAcrossGroups`)
/// e só vale com TODOS os grupos encerrados; antes, a Q-ésima está em disputa.

/// O modo está ligado para esta combinação de campos.
bool isExtraQualifiersMode({
  required int qualifiersPerGroup,
  required int extraQualifiers,
  int overallQualifiers = 0,
}) =>
    overallQualifiers <= 0 && extraQualifiers > 0 && qualifiersPerGroup >= 2;

/// "os 4 melhores 3ºs" / "o melhor 3º".
String _bestPlacedText(int qualifiersPerGroup, int extraQualifiers) =>
    extraQualifiers == 1
        ? 'o melhor $qualifiersPerGroupº'
        : 'os $extraQualifiers melhores $qualifiersPerGroupºs';

/// A regra, em uma frase: "2 por grupo + os 4 melhores 3ºs avançam.".
String extraQualifiersRuleText({
  required int qualifiersPerGroup,
  required int extraQualifiers,
}) =>
    '${extraQualifiersSummaryText(qualifiersPerGroup: qualifiersPerGroup, extraQualifiers: extraQualifiers)} '
    'avançam.';

/// A regra sem verbo: "2 por grupo + os 4 melhores 3ºs".
String extraQualifiersSummaryText({
  required int qualifiersPerGroup,
  required int extraQualifiers,
}) =>
    '${qualifiersPerGroup - 1} por grupo + '
    '${_bestPlacedText(qualifiersPerGroup, extraQualifiers)}';

/// Quem avança, para completar frases ("avançam …", "Passavam …"):
/// "os 2 primeiros e os 4 melhores 3ºs".
String extraQualifiersAdvancingText({
  required int qualifiersPerGroup,
  required int extraQualifiers,
}) {
  final direct = qualifiersPerGroup - 1;
  final directText = direct == 1 ? 'o 1º' : 'os $direct primeiros';
  return '$directText e ${_bestPlacedText(qualifiersPerGroup, extraQualifiers)}';
}

/// O que dizer à Q-ésima enquanto algum grupo não terminou.
String extraQualificationOpenText({
  required int qualifiersPerGroup,
  required int extraQualifiers,
}) =>
    'A vaga dos ${qualifiersPerGroup}ºs sai da comparação entre os grupos: '
    'avança${extraQualifiers == 1 ? '' : 'm'} '
    '${_bestPlacedText(qualifiersPerGroup, extraQualifiers)}.';

/// O que dizer à Q-ésima que ficou fora.
String extraQualificationClosedText({
  required int qualifiersPerGroup,
  required int extraQualifiers,
}) =>
    'Passava${extraQualifiers == 1 ? '' : 'm'} '
    '${_bestPlacedText(qualifiersPerGroup, extraQualifiers)} '
    'entre todos os grupos.';

bool _isPending(TournamentMatch m) =>
    !TournamentMatchStatus.isCompleted(m.status) &&
    !TournamentMatchStatus.isCanceled(m.status);

/// Classificação dos grupos da categoria a partir das partidas da CATEGORIA
/// (grupos + mata-mata) — só as de grupo entram.
List<TournamentPoolStandingsGroup> extraQualifiersStandingsOf({
  required List<TournamentMatch> categoryMatches,
  required int qualifiersPerGroup,
  required int extraQualifiers,
}) {
  final groupMatches = categoryMatches
      .where((m) => m.poolId.trim().isNotEmpty && isGroupStageMatch(m))
      .toList();
  return buildPoolStandingsGroups(
    poolMatches: groupMatches,
    cardsById: const {},
    qualifiersPerGroup: qualifiersPerGroup,
    athleteTeamIds: const {},
    extraQualifiers: extraQualifiers,
    knockoutTeamIds: knockoutTeamIdsOf(categoryMatches),
  );
}

/// Situação da dupla no modo de vagas extras. Recebe as partidas da CATEGORIA.
///
/// - já escalada no mata-mata → classificada;
/// - grupo dela em andamento → em aberto (a eliminação matemática no meio do
///   grupo é de `eliminatedFromGroupPhase`);
/// - grupo encerrado: colocação < Q classifica, > Q elimina;
/// - Q-ésima: eliminada se a 1ª rodada do mata-mata fechou sem ela ou se, com
///   todos os grupos encerrados, não está entre as X melhores; classificada se
///   está; em aberto enquanto algum grupo joga.
OverallQualification extraQualificationOf({
  required List<TournamentMatch> categoryMatches,
  required Set<String> myTeamIds,
  required int qualifiersPerGroup,
  required int extraQualifiers,
}) {
  if (myTeamIds.isEmpty) return OverallQualification.open;
  if (myTeamIds.any(knockoutTeamIdsOf(categoryMatches).contains)) {
    return OverallQualification.qualified;
  }

  final groups = extraQualifiersStandingsOf(
    categoryMatches: categoryMatches,
    qualifiersPerGroup: qualifiersPerGroup,
    extraQualifiers: extraQualifiers,
  );
  TournamentPoolStandingsGroup? myGroup;
  TournamentPoolStandingsRow? myRow;
  for (final group in groups) {
    for (final row in group.rows) {
      if (myTeamIds.contains(row.teamId)) {
        myGroup = group;
        myRow = row;
        break;
      }
    }
    if (myRow != null) break;
  }
  if (myGroup == null || myRow == null) return OverallQualification.open;

  final groupOpen = categoryMatches.any(
    (m) => m.poolId.trim() == myGroup!.poolId && _isPending(m),
  );
  if (groupOpen) return OverallQualification.open;

  if (myRow.rank < qualifiersPerGroup) return OverallQualification.qualified;
  if (myRow.rank > qualifiersPerGroup) return OverallQualification.eliminated;

  // Q-ésima: `qualifies` já traz a comparação entre os grupos (só com todos
  // encerrados) ou a escalação no mata-mata.
  if (myRow.qualifies) return OverallQualification.qualified;
  if (knockoutFirstRoundFilled(categoryMatches) ||
      isGroupStageCompleteForCategory(groups)) {
    return OverallQualification.eliminated;
  }
  return OverallQualification.open;
}
