import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/errors/friendly_error_message.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../data/tournament_inscriptions_repository.dart';
import '../../../domain/overall_qualifiers_logic.dart';
import '../../../domain/tournament_category_key.dart';
import '../../../domain/tournament_detail_model.dart';
import '../../../domain/tournament_discovery_models.dart';
import '../../../domain/tournament_discovery_providers.dart';
import '../../../domain/tournament_group_standings_logic.dart';
import '../../../domain/tournament_groups_deck_logic.dart';
import '../../../domain/tournament_match.dart';
import '../../../domain/tournament_matches_logic.dart';
import '../tournament_detail/tournament_detail_message.dart';
import 'tournament_groups_deck.dart';

/// Partidas de [categoryId] entre as do torneio. Partida de torneio legado
/// guarda o NOME da categoria no lugar do id.
List<TournamentMatch> tournamentCategoryMatchesOf(
  Iterable<TournamentMatch> matches, {
  required List<TournamentCategoryOffer> offers,
  required String categoryId,
}) =>
    [
      for (final match in matches)
        if (match.categoryId == categoryId ||
            offerForCategoryKey(offers, match.categoryId)?.id == categoryId)
          match,
    ];

/// Os grupos de uma categoria no desenho Deslize, com os dados ao vivo do
/// torneio. Precisa de altura definida: é a visão "Grupos" da casca da
/// categoria e o corpo da página de grupos.
class TournamentCategoryGroupsView extends ConsumerWidget {
  const TournamentCategoryGroupsView({
    super.key,
    required this.tournament,
    required this.categoryId,
    required this.onOpenMatch,
  });

  final TournamentDetail tournament;
  final String categoryId;
  final ValueChanged<String> onOpenMatch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offers = tournament.categoryOffers;
    final cardsAsync = ref.watch(tournamentMatchCardsProvider(tournament.id));
    final teamIdsByCategory = ref
            .watch(tournamentUserTeamIdsByCategoryProvider(tournament.id))
            .valueOrNull ??
        const <String, String>{};
    final athleteTeamIds = athleteTeamIdsForHighlight(teamIdsByCategory);
    final resolvedTeamNames = ref
            .watch(
              tournamentCategoryPoolTeamDisplayNamesProvider((
                tournamentId: tournament.id,
                categoryId: categoryId,
              )),
            )
            .valueOrNull ??
        const <String, String>{};

    return cardsAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: AppColors.brand),
      ),
      error: (error, _) => _Message(
        title: 'Grupos indisponíveis',
        message: friendlyErrorMessage(
          error,
          action: 'Não foi possível carregar os grupos',
          logReason: 'torneio:grupos',
        ),
      ),
      data: (cards) {
        final offer = offers.where((o) => o.id == categoryId).firstOrNull;
        if (offer == null) {
          return const _Message(
            title: 'Sem categorias',
            message: 'As categorias ainda não foram publicadas.',
          );
        }
        final categoryMatches = tournamentCategoryMatchesOf(
          [for (final card in cards) card.match],
          offers: offers,
          categoryId: categoryId,
        );
        final pool = poolMatchesForCategory(categoryMatches, '');
        if (pool.isEmpty) {
          return const _Message(
            title: 'Grupos ainda não publicados',
            message:
                'Quando a fase de grupos for gerada para esta categoria, a '
                'classificação aparecerá aqui.',
          );
        }

        final cardsById = {for (final card in cards) card.match.id: card};
        final overall = offer.overallQualifiers;
        final extra = offer.extraQualifiers;
        final groups = buildPoolStandingsGroups(
          poolMatches: pool,
          cardsById: cardsById,
          qualifiersPerGroup: offer.qualifiersPerGroup,
          athleteTeamIds: athleteTeamIds,
          resolvedTeamNamesById: resolvedTeamNames,
          overallQualifiers: overall,
          extraQualifiers: extra,
          knockoutTeamIds: overall > 0 || extra > 0
              ? knockoutTeamIdsOf(categoryMatches)
              : const {},
        );

        return TournamentGroupsDeck(
          // Outra categoria é outro baralho: volta à capa do grupo certo.
          key: ValueKey(categoryId),
          view: buildGroupsDeck(
            groups: groups,
            categoryMatches: categoryMatches,
            cardsById: cardsById,
            athleteTeamIds: athleteTeamIds,
            qualifiersPerGroup: offer.qualifiersPerGroup,
            overallQualifiers: overall,
            extraQualifiers: extra,
            unitPlural: offer.unitLabel,
          ),
          athleteTeamIds: athleteTeamIds,
          unitSingular: offer.unitSingular,
          onOpenMatch: onOpenMatch,
        );
      },
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
        child: TournamentDetailMessageBody(title: title, message: message),
      ),
    );
  }
}
