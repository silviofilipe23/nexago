import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_providers.dart';
import 'package:nexago_app/core/firebase/firebase_providers.dart';
import '../data/league_team_rankings_repository.dart';
import 'league_ranking_models.dart';
import 'tournament_discovery_providers.dart';

final leagueViewerTeamIdsProvider = FutureProvider.autoDispose<Set<String>>((
  ref,
) async {
  final uid = ref.watch(authServiceProvider).currentUser?.uid;
  if (uid == null || uid.trim().isEmpty) return {};
  return ref
      .watch(tournamentTeamsRepositoryProvider)
      .teamIdsForRosterMember(uid);
});

final leagueRankingsRepositoryProvider = Provider<LeagueRankingsRepository>((
  ref,
) {
  return LeagueRankingsRepository(ref.watch(firestoreProvider));
});

final leagueTeamRankingsProvider = StreamProvider.autoDispose
    .family<List<LeagueTeamRankingEntry>, String>((ref, leagueId) {
      final league = ref.watch(leagueDetailProvider(leagueId)).valueOrNull;
      return ref
          .watch(leagueRankingsRepositoryProvider)
          .watchTeamsByLeague(
            leagueId,
            fallbackMode:
                league?.countingStagesMode ?? LeaguePointsCountingMode.best4Of6,
          );
    });

final leagueAthleteRankingsProvider = StreamProvider.autoDispose
    .family<List<LeagueAthleteRankingEntry>, String>((ref, leagueId) {
      final league = ref.watch(leagueDetailProvider(leagueId)).valueOrNull;
      return ref
          .watch(leagueRankingsRepositoryProvider)
          .watchAthletesByLeague(
            leagueId,
            fallbackMode:
                league?.countingStagesMode ?? LeaguePointsCountingMode.best4Of6,
          );
    });
