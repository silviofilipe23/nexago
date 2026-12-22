import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/auth/auth_providers.dart';
import '../../data/match_history/athlete_match_history_repository.dart';
import '../../../tournaments/domain/kob/kob_athlete_history.dart';
import '../../../tournaments/domain/tournament_discovery_providers.dart';
import '../../../tournaments/domain/tournament_match_status.dart';
import '../../../tournaments/domain/tournament_matches_logic.dart';
import 'athlete_tournament_detail_mapper.dart';
import 'athlete_tournament_detail_models.dart';

final athleteTournamentDetailProvider = FutureProvider.autoDispose
    .family<AthleteTournamentDetail?, String>((ref, tournamentId) async {
  final id = tournamentId.trim();
  if (id.isEmpty) return null;

  final uid = (ref.watch(authProvider).valueOrNull?.uid ?? '').trim();
  if (uid.isEmpty) return null;

  final bundle =
      await ref.read(athleteMatchHistoryRepositoryProvider).fetchHistory(uid);
  final summary = bundle.tournaments
      .where((t) => t.tournamentId == id || t.id == id)
      .firstOrNull;
  if (summary == null) return null;

  final tournamentDoc = await ref
      .read(tournamentsRepositoryProvider)
      .watchTournamentDetail(id)
      .first;

  final teams =
      await ref.read(tournamentTeamsRepositoryProvider).teamsForAthlete(uid);
  final teamIds = {for (final team in teams) team.id};
  final rawMatches = await ref
      .read(tournamentMatchesRepositoryProvider)
      .getByAthleteTeams(teams);
  final tournamentMatches = rawMatches
      .where(
        (m) =>
            m.tournamentId == id && TournamentMatchStatus.isCompleted(m.status),
      )
      .toList();

  final myMatches = [
    for (final match in tournamentMatches)
      if (matchSideOfAnyTeam(match, teamIds) != null) match,
  ];
  if (myMatches.isEmpty) return null;
  final opponentIds = {
    for (final match in myMatches)
      if (!match.isKingOfBeach)
        if (match.opponentTeamIdFor(athleteTeamIdInMatch(match, teamIds)!)
            case final opponent?)
          opponent,
  };

  final enrichment = ref.read(tournamentMatchEnrichmentServiceProvider);
  final opponentNames = <String, String>{};
  for (final opponentId in opponentIds) {
    opponentNames[opponentId] = await enrichment.teamDisplayName(
      teamId: opponentId,
    );
  }

  final kobCards = await enrichment.enrichMatches([
    for (final match in myMatches)
      if (match.isKingOfBeach) match,
  ]);

  return buildAthleteTournamentDetail(
    tournamentId: id,
    summary: summary,
    tournamentDoc: tournamentDoc,
    tournamentMatches: tournamentMatches,
    athleteTeamIds: teamIds,
    opponentNames: opponentNames,
    kobNames: {
      for (final card in kobCards)
        if (kobMatchNamesFor(card, teamIds) case final names?)
          card.match.id: names,
    },
  );
});
