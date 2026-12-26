import 'package:intl/intl.dart';

import '../../../tournaments/domain/kob/kob_athlete_history.dart';
import '../../../tournaments/domain/kob/kob_labels.dart';
import '../../../tournaments/domain/tournament_detail_model.dart';
import '../../../tournaments/domain/tournament_match.dart';
import '../../../tournaments/domain/tournament_match_display.dart';
import '../../../tournaments/domain/tournament_match_status.dart';
import '../../../tournaments/domain/tournament_matches_logic.dart';
import 'athlete_match_history_models.dart';
import 'athlete_tournament_detail_mapper.dart';

class TournamentHistoryMeta {
  const TournamentHistoryMeta({
    this.venue = '',
    this.periodLabel = '',
  });

  final String venue;
  final String periodLabel;
}

class AthleteMatchHistoryMapperContext {
  const AthleteMatchHistoryMapperContext({
    required this.athleteTeamIds,
    required this.tournamentNames,
    required this.teamDisplayNames,
    this.tournamentDetails = const {},
    this.kobNames = const {},
  });

  final Set<String> athleteTeamIds;
  final Map<String, String> tournamentNames;
  final Map<String, String> teamDisplayNames;
  final Map<String, TournamentDetail> tournamentDetails;

  /// Rei/Rainha da Praia: adversários e parceiro de cada jogo, por id da
  /// partida. As duplas mudam a cada rodada, então não há nome por equipe.
  final Map<String, KobMatchNames> kobNames;
}

AthleteMatchHistoryItem? mapMatchToHistoryItem({
  required TournamentMatch match,
  required AthleteMatchHistoryMapperContext context,
}) {
  if (!TournamentMatchStatus.isCompleted(match.status)) return null;

  final athleteTeamId = athleteTeamIdInMatch(match, context.athleteTeamIds);
  if (athleteTeamId == null) return null;

  final playedAt = playedAtForMatch(match);
  if (playedAt == null) return null;

  final kob = match.kob;
  final kobNames = context.kobNames[match.id];
  final opponentTeamId =
      kob == null ? match.opponentTeamIdFor(athleteTeamId) : null;
  final opponentLabel = kobNames?.opponents ??
      (opponentTeamId != null
          ? context.teamDisplayNames[opponentTeamId] ?? opponentTeamId
          : 'Adversário');

  final tournamentName =
      context.tournamentNames[match.tournamentId] ?? 'Torneio';
  final categoryLabel = resolveTournamentCategoryLabel(
    categoryId: match.categoryId,
    tournamentDoc: context.tournamentDetails[match.tournamentId],
  );
  final competitionLabel = categoryLabel.isEmpty
      ? tournamentName
      : '$tournamentName · $categoryLabel';

  final isWin = match.athleteTeamWon(athleteTeamId);
  final scoreDisplay = scoreDisplayForAthleteTeam(
    match: match,
    athleteTeamId: athleteTeamId,
  );
  final setsDisplay = setsSummaryForAthleteTeam(
    match: match,
    athleteTeamId: athleteTeamId,
  );

  return AthleteMatchHistoryItem(
    id: match.id,
    playedAt: playedAt,
    result: isWin ? AthleteMatchResult.win : AthleteMatchResult.loss,
    opponentLabel: opponentLabel,
    competitionLabel: competitionLabel,
    scoreDisplay: scoreDisplay,
    setsDisplay: setsDisplay.isEmpty ? null : setsDisplay,
    partnerLabel: kobNames?.partnerLabel,
    stageLabel: kob == null ? null : kobPhaseLabel(kob),
    teamLabel: kob == null ? context.teamDisplayNames[athleteTeamId] : null,
    phaseLabel: kob == null ? matchRoundLabel(match) : null,
  );
}

/// Colocação no Rei/Rainha da Praia, só quando o torneio foi disputado em uma
/// categoria: com mais de uma, o selo não diria de qual delas é.
int _kobPlacementInTournament({
  required List<TournamentMatch> matches,
  required TournamentDetail? tournamentDoc,
  required Set<String> athleteTeamIds,
}) {
  final categoryIds = {for (final match in matches) match.categoryId};
  if (categoryIds.length != 1 || !matches.first.isKingOfBeach) return 0;
  final offer = findTournamentCategoryOffer(
    tournamentDoc: tournamentDoc,
    categoryId: categoryIds.first,
  );
  return kobPlacementOf(
        myCategoryMatches: matches,
        state: offer?.kob,
        myTeamIds: athleteTeamIds,
      ) ??
      0;
}

List<AthleteTournamentHistoryItem> buildTournamentHistoryItems({
  required List<AthleteMatchHistoryItem> matches,
  required List<TournamentMatch> rawMatches,
  required Set<String> athleteTeamIds,
  required Map<String, String> tournamentNames,
  Map<String, TournamentHistoryMeta> tournamentMeta = const {},
  Map<String, TournamentDetail> tournamentDetails = const {},
}) {
  final byTournament = <String, List<TournamentMatch>>{};
  for (final match in rawMatches) {
    if (match.tournamentId.isEmpty) continue;
    byTournament.putIfAbsent(match.tournamentId, () => []).add(match);
  }

  final items = <AthleteTournamentHistoryItem>[];
  for (final entry in byTournament.entries) {
    final tournamentId = entry.key;
    final tournamentMatches = entry.value;
    var wins = 0;
    var losses = 0;
    String? categoryLabel;
    DateTime? latestPlayedAt;

    for (final match in tournamentMatches) {
      final teamId = athleteTeamIdInMatch(match, athleteTeamIds);
      if (teamId == null || !TournamentMatchStatus.isCompleted(match.status)) {
        continue;
      }
      categoryLabel ??= resolveTournamentCategoryLabel(
        categoryId: match.categoryId,
        tournamentDoc: tournamentDetails[tournamentId],
      );
      final playedAt = playedAtForMatch(match);
      if (playedAt != null &&
          (latestPlayedAt == null || playedAt.isAfter(latestPlayedAt))) {
        latestPlayedAt = playedAt;
      }
      if (match.athleteTeamWon(teamId)) {
        wins++;
      } else if (match.winnerId?.trim().isNotEmpty == true) {
        losses++;
      }
    }

    if (wins + losses == 0) continue;

    final meta = tournamentMeta[tournamentId] ?? const TournamentHistoryMeta();
    final periodLabel = meta.periodLabel.isNotEmpty
        ? meta.periodLabel
        : (latestPlayedAt != null
            ? formatTournamentPeriodFromDate(latestPlayedAt)
            : '');

    final placement = _kobPlacementInTournament(
      matches: tournamentMatches,
      tournamentDoc: tournamentDetails[tournamentId],
      athleteTeamIds: athleteTeamIds,
    );

    items.add(
      AthleteTournamentHistoryItem(
        id: tournamentId,
        tournamentId: tournamentId,
        name: tournamentNames[tournamentId] ?? 'Torneio',
        venue: meta.venue,
        periodLabel: periodLabel,
        categoryLabel: categoryLabel ?? '',
        genderLabel: inferGenderLabel(categoryLabel ?? ''),
        placement: placement,
        medal: AthleteTournamentHistoryItem.medalForPlacement(placement),
        wins: wins,
        losses: losses,
      ),
    );
  }

  items.sort((a, b) {
    final aDate = _parsePeriodLabel(a.periodLabel);
    final bDate = _parsePeriodLabel(b.periodLabel);
    if (aDate != null && bDate != null) {
      return bDate.compareTo(aDate);
    }
    return a.name.compareTo(b.name);
  });
  return items;
}

String formatTournamentPeriodFromDate(DateTime date) {
  return DateFormat('MMM yyyy', 'pt_BR').format(date).toUpperCase();
}

String formatTournamentVenue(String location, String city) {
  final loc = location.trim();
  final c = city.trim();
  if (loc.isEmpty && c.isEmpty) return '';
  if (loc.isEmpty) return c;
  if (c.isEmpty) return loc;
  return '$loc · $c';
}

TournamentHistoryMeta metaFromTournamentDetail(TournamentDetail? detail) {
  if (detail == null) return const TournamentHistoryMeta();
  return TournamentHistoryMeta(
    venue: formatTournamentVenue(detail.location, detail.city),
    periodLabel: detail.dateLabel.trim().isNotEmpty
        ? detail.dateLabel.trim().toUpperCase()
        : formatTournamentPeriodFromDate(detail.startDate),
  );
}

String inferGenderLabel(String categoryId) {
  final value = categoryId.toLowerCase();
  if (value.contains('masc') || value.contains('masculino')) return 'MASC';
  if (value.contains('fem') || value.contains('feminino')) return 'FEM';
  if (value.contains('misto') || value.contains('mista')) return 'MISTO';
  return '';
}

DateTime? _parsePeriodLabel(String label) {
  if (label.trim().isEmpty) return null;
  try {
    return DateFormat('MMM yyyy', 'pt_BR').parse(label.toLowerCase());
  } catch (_) {
    return null;
  }
}
