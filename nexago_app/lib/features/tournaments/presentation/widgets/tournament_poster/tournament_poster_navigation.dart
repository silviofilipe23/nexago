import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../../core/router/routes.dart';
import '../../../../arenas/domain/arena_booking_success_actions.dart';
import '../../../domain/tournament_poster_models.dart';

/// Para onde o detalhe do torneio leva. Todas as rotas saem de um lugar só; a
/// barreira de acesso da inscrição fica com a página.
class TournamentPosterNavigation {
  const TournamentPosterNavigation(this._context, this._tournamentId);

  final BuildContext _context;
  final String _tournamentId;

  void _push(String name, [Map<String, String> params = const {}]) {
    _context.pushNamed(
      name,
      pathParameters: {'tournamentId': _tournamentId, ...params},
    );
  }

  void openRegistration({String? categoryId}) {
    _context.pushNamed(
      AppRouteNames.tournamentRegistration,
      pathParameters: {'tournamentId': _tournamentId},
      queryParameters: {if (categoryId != null) 'categoryId': categoryId},
    );
  }

  void openCategories() => _push(AppRouteNames.tournamentCategories);

  void openCategory(String categoryId) =>
      _push(AppRouteNames.tournamentCategoryView, {'categoryId': categoryId});

  void openGroup(PosterTicketGroup group) => _push(
    AppRouteNames.tournamentGroupView,
    {'categoryId': group.categoryId, 'poolId': group.poolId},
  );

  void openMatch(String matchId) =>
      _push(AppRouteNames.publicMatchLive, {'matchId': matchId});

  void openMyRegistration() => _push(AppRouteNames.tournamentMyRegistration);

  void openEnrolledTeams() => _push(AppRouteNames.tournamentEnrolledAthletes);

  /// Inscrição sem equipe gravada não tem perfil: abre a lista.
  void openTeam(PosterTeam team) {
    final teamId = team.teamId.trim();
    if (teamId.isEmpty) return openEnrolledTeams();
    _context.pushNamed(
      AppRouteNames.teamProfile,
      pathParameters: {'teamId': teamId},
    );
  }

  void openPredictions() => _push(AppRouteNames.tournamentPredictions);

  void openPodium() => _push(AppRouteNames.tournamentPodium);

  void openFocus() => _push(AppRouteNames.tournamentFocus);

  void openReview() => _push(AppRouteNames.tournamentReview);

  void openOrganizer(String organizerId) {
    _context.pushNamed(
      AppRouteNames.organizerPublicProfile,
      pathParameters: {'organizerId': organizerId},
    );
  }

  Future<void> openRoute(PosterVenue venue) async {
    final url = ArenaBookingSuccessActions.buildMapsSearchUrl(venue.mapsQuery);
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }
}
