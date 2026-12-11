import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../arenas/domain/arena_club_providers.dart';
import '../../../arenas/domain/arenas_providers.dart';
import '../../../friendly_match/domain/friendly_match_providers.dart';
import '../../../tournaments/domain/tournament_discovery_providers.dart';
import '../athlete_profile_providers.dart';
import 'jogar_hub_logic.dart';

/// Selos ao vivo dos cards do hub ("12 arenas", "2 inscrições abertas"...).
/// Cada um é opcional: enquanto carrega, sem dado ou com erro de leitura, o
/// card só fica sem selo — nunca derruba a aba.
class JogarHubBadges {
  const JogarHubBadges({
    this.courts,
    this.tournaments,
    this.clubinho,
    this.boraJogar,
  });

  final String? courts;
  final String? tournaments;
  final String? clubinho;
  final String? boraJogar;

  String? of(JogarDestination d) => switch (d) {
        JogarDestination.courts => courts,
        JogarDestination.tournaments => tournaments,
        JogarDestination.clubinho => clubinho,
        JogarDestination.boraJogar => boraJogar,
        _ => null,
      };
}

final jogarHubBadgesProvider = Provider.autoDispose<JogarHubBadges>((ref) {
  final city = ref.watch(athleteProfileProvider).valueOrNull?.city ?? '';
  final arenas = ref.watch(partnerArenasStreamProvider).valueOrNull;
  final tournaments = ref.watch(discoveryTournamentsProvider).valueOrNull;
  final sessions = ref.watch(openClubSessionsProvider).valueOrNull;
  final pending = ref.watch(friendlyMatchPendingCountProvider);

  return JogarHubBadges(
    courts: arenas == null
        ? null
        : courtsBadgeLabel(countArenasInCity(arenas, city)),
    tournaments: tournaments == null
        ? null
        : tournamentsBadgeLabel(
            countOpenTournaments(tournaments, now: DateTime.now()),
          ),
    clubinho: sessions == null
        ? null
        : clubinhoBadgeLabel(countClubSessionsWithSpots(sessions)),
    boraJogar: boraJogarBadgeLabel(pending),
  );
});
