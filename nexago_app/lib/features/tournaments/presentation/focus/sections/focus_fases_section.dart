import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/router/routes.dart';
import '../../../domain/tournament_detail_model.dart';
import '../../../domain/tournament_discovery_models.dart';
import '../../../domain/tournament_discovery_providers.dart';
import '../../widgets/kob/kob_phases_panel.dart';
import '../focus_bottom_clearance.dart';
import '../focus_court_action.dart';
import '../focus_primary_action.dart';
import '../focus_section.dart';

/// Seção "Fases" do Focus, só no Rei/Rainha da Praia: a tabela individual e as
/// rodadas de cada fase, com a linha do atleta em destaque.
///
/// Toma o lugar de "Grupo" e "Chave". O painel é o mesmo da visão da categoria
/// ([KobPhasesPanel]), para o Focus não discordar do que o atleta vê fora dele.
class FocusFasesSection extends ConsumerWidget {
  const FocusFasesSection({
    super.key,
    required this.tournament,
    required this.categoryId,
    required this.athleteTeamIds,
  });

  final TournamentDetail tournament;
  final String categoryId;
  final Set<String> athleteTeamIds;

  TournamentCategoryOffer? get _offer {
    for (final offer in tournament.categoryOffers) {
      if (offer.id == categoryId) return offer;
    }
    return null;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offer = _offer;
    if (offer == null) return const SizedBox.shrink();

    final cards =
        ref.watch(tournamentMatchCardsProvider(tournament.id)).valueOrNull ??
        const [];

    // Sem recuo próprio no topo: a casca já afasta as seções do cabeçalho.
    return FocusPrimaryActionPublisher(
      section: FocusSection.fases,
      action: focusCourtActionOf(
        tournament: tournament,
        cards: cards,
        athleteTeamIds: athleteTeamIds,
      ),
      child: KobPhasesPanel(
        offer: offer,
        categoryCards: [
          for (final card in cards)
            if (card.match.categoryId == categoryId) card,
        ],
        athleteTeamIds: athleteTeamIds,
        bottomPadding: focusBottomClearance(context),
        onOpenMatch: (matchId) => context.pushNamed(
          AppRouteNames.athleteMatchDetail,
          pathParameters: {'matchId': matchId},
          queryParameters: {AppRoutes.matchDetailFromTournamentQuery: '1'},
        ),
      ),
    );
  }
}
