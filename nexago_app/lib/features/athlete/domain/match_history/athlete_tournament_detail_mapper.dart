import 'package:intl/intl.dart';

import '../../../tournaments/domain/kob/kob_athlete_history.dart';
import '../../../tournaments/domain/kob/kob_words.dart';
import '../../../tournaments/domain/tournament_detail_logic.dart';
import '../../../tournaments/domain/tournament_detail_model.dart';
import '../../../tournaments/domain/tournament_discovery_models.dart';
import '../../../tournaments/domain/tournament_match.dart';
import '../../../tournaments/domain/tournament_match_display.dart';
import '../../../tournaments/domain/tournament_matches_logic.dart';
import 'athlete_match_history_models.dart';
import 'athlete_tournament_detail_models.dart';

/// XP de uma vitória em torneio, como a tela sempre mostrou.
const _xpPerWin = 40;

/// Palavras do Rei/Rainha da Praia quando TODA a campanha foi neste formato;
/// `null` em qualquer outro caso.
KobWords? _kobCampaignWords(
  List<TournamentMatch> matches,
  TournamentDetail? tournamentDoc,
) {
  if (matches.isEmpty || !matches.every((m) => m.isKingOfBeach)) return null;
  final offer = findTournamentCategoryOffer(
    tournamentDoc: tournamentDoc,
    categoryId: matches.first.categoryId,
  );
  return offer == null ? KobWords.male : kobWordsForCategory(offer);
}

/// [athleteTeamIds] são todas as equipes do atleta: cada partida resolve o lado
/// dele sozinha. [kobNames] traz adversários e parceiro dos jogos do Rei/Rainha
/// da Praia, por id da partida.
AthleteTournamentDetail buildAthleteTournamentDetail({
  required String tournamentId,
  required AthleteTournamentHistoryItem summary,
  required TournamentDetail? tournamentDoc,
  required List<TournamentMatch> tournamentMatches,
  required Set<String> athleteTeamIds,
  required Map<String, String> opponentNames,
  Map<String, KobMatchNames> kobNames = const {},
}) {
  final kobWords = _kobCampaignWords(tournamentMatches, tournamentDoc);
  final placementLabel = switch (summary.placement) {
    1 when kobWords != null =>
      '${kobWords.fullTitle.toUpperCase()} • 1º LUGAR',
    1 => 'CAMPEÃO • 1º LUGAR',
    2 => '2º LUGAR',
    3 => '3º LUGAR',
    _ when summary.placement > 0 => '${summary.placement}º LUGAR',
    _ => 'CAMPANHA',
  };

  final periodLabel = tournamentDoc?.dateLabel.trim().isNotEmpty == true
      ? tournamentDoc!.dateLabel
      : summary.periodLabel;
  final categoryOffer = findTournamentCategoryOffer(
    tournamentDoc: tournamentDoc,
    categoryId: summary.categoryLabel,
  );
  final categoryLabel = resolveTournamentCategoryLabel(
    categoryId: summary.categoryLabel,
    tournamentDoc: tournamentDoc,
  );
  final genderLabel = categoryOffer != null
      ? tournamentCategoryGenderTag(categoryOffer)
      : summary.genderLabel;
  final metaParts = [
    if (categoryLabel.isNotEmpty) categoryLabel,
    if (genderLabel.isNotEmpty) genderLabel,
    if (periodLabel.isNotEmpty) periodLabel,
  ];
  final metaLabel = metaParts.join(' · ');

  final venueName = tournamentDoc?.location.trim().isNotEmpty == true
      ? tournamentDoc!.location
      : (summary.venue.isNotEmpty ? summary.venue : '—');
  final venueCity =
      tournamentDoc?.city.trim().isNotEmpty == true ? tournamentDoc!.city : '—';

  final games = summary.wins + summary.losses;
  final undefeated = kobWords?.isFemale ?? false ? 'INVICTA' : 'INVICTO';
  final tag = summary.losses == 0 && summary.wins > 0 ? undefeated : 'CAMPANHA';
  // O Rei/Rainha da Praia não dá XP: as vitórias dele ficam fora da conta.
  final winsWithXp = summary.wins -
      tournamentMatches
          .where(
            (m) => m.isKingOfBeach && matchWonByAnyTeam(m, athleteTeamIds),
          )
          .length;

  return AthleteTournamentDetail(
    tournamentId: tournamentId,
    name: tournamentDoc?.name ?? summary.name,
    championBadgeLabel: placementLabel,
    metaLabel: metaLabel.isNotEmpty ? metaLabel : 'Torneio',
    gamesCount: games,
    wins: summary.wins,
    losses: summary.losses,
    xpEarned: kobWords == null ? winsWithXp * _xpPerWin : null,
    venueName: venueName,
    venueCity: venueCity,
    partner: const AthleteTournamentPartner(
      initials: '—',
      avatarColor: 0xFF2BD17E,
      name: 'Sua dupla',
      monthsTogetherLabel: '',
    ),
    formatInfo: kobWords == null
        ? null
        : AthleteTournamentFormatInfo(
            name: kobWords.fullTitle,
            note: kobWords.isFemale
                ? 'Parceira diferente a cada rodada'
                : 'Parceiro diferente a cada rodada',
          ),
    campaignTag: tag,
    matches: _campaignMatches(
      tournamentMatches: tournamentMatches,
      athleteTeamIds: athleteTeamIds,
      opponentNames: opponentNames,
      kobNames: kobNames,
    ),
  );
}

List<AthleteTournamentCampaignMatch> _campaignMatches({
  required List<TournamentMatch> tournamentMatches,
  required Set<String> athleteTeamIds,
  required Map<String, String> opponentNames,
  required Map<String, KobMatchNames> kobNames,
}) {
  // A campanha do atleta é uma sequência de DUELOS: rótulo de fase, adversário
  // e placar saem dos dois lados. Uma rodada KOTC sairia daqui como "vs
  // Adversário" num "Grupo C1" que é a quadra, não um grupo — ela tem a sua
  // própria leitura (tabela da rodada), fora desta lista.
  final sorted = tournamentMatches.where((m) => m.isDuel).toList();
  sorted.sort((a, b) {
    final aDate = playedAtForMatch(a);
    final bDate = playedAtForMatch(b);
    if (aDate == null && bDate == null) {
      return a.matchNumber.compareTo(b.matchNumber);
    }
    if (aDate == null) return -1;
    if (bDate == null) return 1;
    return aDate.compareTo(bDate);
  });

  return sorted.map((match) {
    final athleteTeamId = athleteTeamIdInMatch(match, athleteTeamIds) ?? '';
    final names = kobNames[match.id];
    final opponent = names?.opponents ??
        opponentNames[match.opponentTeamIdFor(athleteTeamId)] ??
        'Adversário';
    final stageLabel = match.poolId.trim().isNotEmpty
        ? 'Grupo ${match.poolId.trim()}'
        : matchRoundLabel(match);
    final playedAt = playedAtForMatch(match) ?? DateTime.now();
    final score = scoreDisplayForAthleteTeam(
      match: match,
      athleteTeamId: athleteTeamId,
    ).replaceAll(',', ' · ');

    return AthleteTournamentCampaignMatch(
      id: match.id,
      matchId: match.id,
      stageLabel: stageLabel.toUpperCase(),
      playedAt: playedAt,
      opponentLabel: 'vs $opponent',
      partnerLabel: names?.partnerLabel,
      scoreDisplay: score,
      result: match.athleteTeamWon(athleteTeamId)
          ? AthleteMatchResult.win
          : AthleteMatchResult.loss,
      isFinal: match.matchType.toLowerCase().contains('final'),
    );
  }).toList();
}

TournamentCategoryOffer? findTournamentCategoryOffer({
  TournamentDetail? tournamentDoc,
  required String categoryId,
}) {
  final id = categoryId.trim();
  if (id.isEmpty || tournamentDoc == null) return null;

  for (final offer in tournamentDoc.categoryOffers) {
    if (offer.id.trim() == id) return offer;
  }
  return null;
}

String resolveTournamentCategoryLabel({
  required String categoryId,
  TournamentDetail? tournamentDoc,
}) {
  final id = categoryId.trim();
  if (id.isEmpty) return '';

  final offer = findTournamentCategoryOffer(
    tournamentDoc: tournamentDoc,
    categoryId: id,
  );
  final name = offer?.name.trim() ?? '';
  if (name.isNotEmpty) return name;

  return id;
}

String formatTournamentPeriodLabel(TournamentDetail? detail) {
  if (detail == null) return '';
  if (detail.dateLabel.trim().isNotEmpty) return detail.dateLabel;
  final start = DateFormat('MMM yyyy', 'pt_BR').format(detail.startDate);
  final end = detail.endDate;
  if (end == null) return start.toUpperCase();
  return '${DateFormat('d MMM', 'pt_BR').format(detail.startDate)} – '
      '${DateFormat('d MMM yyyy', 'pt_BR').format(end)}';
}
