import '../../../../core/sports/sport_catalog.dart';
import '../../../arenas/domain/booking_story.dart';
import '../tournament_detail_model.dart';
import '../tournament_discovery_models.dart';
import '../tournament_match.dart';
import '../tournament_match_card_view_model.dart';
import '../tournament_match_status.dart';
import '../tournament_matches_logic.dart';
import 'campaign_share_data.dart';
import 'campaign_story.dart';

/// O story da campanha do atleta numa categoria: o mesmo no Modo Focus e no
/// pódio do torneio. `null` sem partida encerrada dele.
///
/// [categoryId] é o valor gravado nas partidas (`matches.categoryId`), que em
/// torneio legado é o nome da categoria.
CampaignStoryData? buildCampaignStory({
  required TournamentDetail tournament,
  required TournamentCategoryOffer? offer,
  required String categoryId,
  required List<TournamentMatch> categoryMatches,
  required Set<String> myTeamIds,
  required String Function(String teamId, [String? fallback]) nameOf,
  required List<TournamentMatchCardPlayerViewModel> Function(String teamId)
  playersOf,
}) {
  // O story de campanha conta a história de UMA dupla. No Rei/Rainha da Praia
  // a dupla muda a cada rodada: sem story até ele ter arte própria.
  if (offer?.isKingOfBeach ?? false) return null;
  final played = categoryMatches
      .where(
        (m) =>
            matchSideOfAnyTeam(m, myTeamIds) != null &&
            TournamentMatchStatus.isCompleted(m.status),
      )
      .firstOrNull;
  if (played == null) return null;

  final myTeamId = matchSideOfAnyTeam(played, myTeamIds) == 'A'
      ? played.teamAId
      : played.teamBId;
  final players = playersOf(myTeamId);
  return CampaignStoryData(
    campaign: buildCampaignShareData(
      matches: categoryMatches,
      categoryId: categoryId,
      myTeamIds: myTeamIds,
      teamName: nameOf(myTeamId, ''),
      players: [
        for (final p in players)
          CampaignPlayer(initial: p.initials, photo: p.avatarUrl),
      ],
      categoryLine: offer?.name ?? '',
      tournamentName: tournament.name,
      locationName: tournament.location,
      dateRangeLabel: tournament.dateLabel,
      duoNameOf: nameOf,
    ),
    people: [
      for (final p in players)
        BookingStoryPerson(
          firstName: p.name.trim().split(RegExp(r'\s+')).first,
          initials: p.initials,
          avatarUrl: p.avatarUrl,
        ),
    ],
    sportLabel: SportCatalog.labelOf(tournament.sport),
  );
}
