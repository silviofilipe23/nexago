import '../tournament_match.dart';
import '../tournament_match_card_view_model.dart';
import '../tournament_matches_logic.dart';
import 'kob_athletes.dart';
import 'kob_category.dart';
import 'kob_phases_view.dart';

/// O jogo do Rei/Rainha da Praia no histórico do atleta: contra quem e ao lado
/// de quem ele jogou NAQUELE jogo.
class KobMatchNames {
  const KobMatchNames({required this.opponents, this.partner});

  /// "Bia / Carla".
  final String opponents;

  /// Quem jogou ao lado; `null` quando o nome não carregou.
  final String? partner;

  /// "com Fulana".
  String? get partnerLabel => partner == null ? null : 'com $partner';
}

/// `null` quando a partida não é do formato ou o atleta não joga nela.
KobMatchNames? kobMatchNamesFor(
  TournamentMatchCardViewModel card,
  Set<String> myTeamIds,
) {
  final info = card.match.kob;
  final teamId = athleteTeamIdInMatch(card.match, myTeamIds);
  if (info == null || teamId == null) return null;

  final partnerId = info.partnerOf(teamId);
  final partner = partnerId == null
      ? null
      : KobAthletes.fromCards([card]).playerOf(partnerId)?.name.trim();
  final rivals = info.sideOf(teamId) == 'A' ? card.teamB : card.teamA;
  return KobMatchNames(
    opponents: rivals.displayName,
    partner: partner == null || partner.isEmpty ? null : partner,
  );
}

/// Colocação do atleta na categoria: 1, 2 ou 3, ou `null`.
///
/// O título é da finalista do lado vencedor, e o vice da outra finalista. Quem
/// jogou a final como parceiro escolhido não sobe ao pódio por ela; o 3º lugar
/// é o que o servidor gravou ao montar a final.
int? kobPlacementOf({
  required List<TournamentMatch> myCategoryMatches,
  required KobCategoryState? state,
  required Set<String> myTeamIds,
}) {
  final podium = kobPodiumOf(myCategoryMatches);
  if (podium != null) {
    if (myTeamIds.contains(podium.champion)) return 1;
    if (myTeamIds.contains(podium.runnerUp)) return 2;
  }
  return myTeamIds.contains(state?.finalSnapshot?.third) ? 3 : null;
}
