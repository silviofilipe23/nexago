import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:nexago_app/core/layout/nexa_content_width.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import '../../../core/errors/friendly_error_message.dart';
import '../../../core/router/routes.dart';
import '../data/tournament_inscriptions_repository.dart';
import '../domain/tournament_detail_model.dart';
import '../domain/tournament_discovery_models.dart';
import '../domain/tournament_discovery_providers.dart';
import '../domain/tournament_groups_deck_logic.dart';
import '../domain/tournament_matches_logic.dart';
import 'widgets/groups_deck/groups_deck_atoms.dart';
import 'widgets/groups_deck/groups_deck_category_sheet.dart';
import 'widgets/groups_deck/tournament_category_groups_view.dart';
import 'widgets/tournament_detail/tournament_detail_subpage_scaffold.dart';

/// `/torneios/:tournamentId/grupos`: a fase de grupos do torneio no desenho
/// Deslize. A categoria troca pela folha que abre no nome dela.
class TournamentGroupsPage extends ConsumerStatefulWidget {
  const TournamentGroupsPage({super.key, required this.tournamentId});

  final String tournamentId;

  @override
  ConsumerState<TournamentGroupsPage> createState() =>
      _TournamentGroupsPageState();
}

class _TournamentGroupsPageState extends ConsumerState<TournamentGroupsPage> {
  String? _categoryId;

  void _openMatch(String matchId) {
    final id = matchId.trim();
    if (id.isEmpty) return;
    context.pushNamed(
      AppRouteNames.athleteMatchDetail,
      pathParameters: {'matchId': id},
      queryParameters: {AppRoutes.matchDetailFromTournamentQuery: '1'},
    );
  }

  Widget _message(String text) => TournamentDetailSubpageScaffold(
        title: 'Grupos',
        slivers: [
          SliverToBoxAdapter(
            child:
                Padding(padding: const EdgeInsets.all(24), child: Text(text)),
          ),
        ],
      );

  /// A categoria na tela: a que foi escolhida na folha; sem escolha, a que o
  /// atleta joga; sem inscrição, a primeira do torneio.
  TournamentCategoryOffer? _offerOf(
    TournamentDetail tournament,
    Set<String> registeredIds,
  ) {
    final offers = tournament.categoryOffers;
    if (offers.isEmpty) return null;
    final chosen = offers.where((o) => o.id == _categoryId).firstOrNull;
    if (chosen != null) return chosen;
    return offers.where((o) => registeredIds.contains(o.id)).firstOrNull ??
        offers.first;
  }

  @override
  Widget build(BuildContext context) {
    final tournamentAsync = ref.watch(
      tournamentDetailProvider(widget.tournamentId),
    );

    return tournamentAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator(color: AppColors.brand)),
      ),
      error: (e, _) => _message(
        friendlyErrorMessage(
          e,
          action: 'Não foi possível carregar os grupos',
          logReason: 'torneio:grupos',
        ),
      ),
      data: (tournament) {
        if (tournament == null) return _message('Torneio não encontrado.');

        final offers = tournament.categoryOffers;
        final teamIdsByCategory = ref
                .watch(tournamentUserTeamIdsByCategoryProvider(tournament.id))
                .valueOrNull ??
            const <String, String>{};
        final registrations = ref
                .watch(
                  tournamentUserRegistrationsByCategoryProvider(tournament.id),
                )
                .valueOrNull ??
            const <String, UserCategoryRegistration>{};
        final registeredIds = {
          for (final offer in offers)
            if (athleteTeamIdForCategory(teamIdsByCategory, offer.id) != null ||
                registrations.containsKey(offer.id))
              offer.id,
        };
        final offer = _offerOf(tournament, registeredIds);
        if (offer == null) {
          return _message('As categorias ainda não foram publicadas.');
        }

        final cards = ref
                .watch(tournamentMatchCardsProvider(tournament.id))
                .valueOrNull ??
            const [];
        final progress = groupsDeckProgress(
          poolMatchesForCategory(
            tournamentCategoryMatchesOf(
              [for (final card in cards) card.match],
              offers: offers,
              categoryId: offer.id,
            ),
            '',
          ),
        );

        return Scaffold(
          backgroundColor: context.themeColors.canvas,
          body: NexaReadableInset(
            builder: (_, inset) => Padding(
              padding: EdgeInsets.symmetric(horizontal: inset),
              child: Column(
                children: [
                  GroupsDeckTextScale(
                    child: _Header(
                      offer: offer,
                      meta: progress.total == 0
                          ? groupsDeckCategoryMeta(offer)
                          : '${progress.done} de '
                              '${groupsDeckPlural(progress.total, 'jogo', 'jogos')}',
                      canSwitch: offers.length > 1,
                      onBack: () => tournamentDetailSubpageBack(context),
                      onCategory: () async {
                        final picked = await showGroupsDeckCategorySheet(
                          context,
                          tournamentName: tournament.name,
                          offers: offers,
                          selectedId: offer.id,
                          registeredIds: registeredIds,
                        );
                        if (picked != null && mounted) {
                          setState(() => _categoryId = picked);
                        }
                      },
                    ),
                  ),
                  Expanded(
                    child: TournamentCategoryGroupsView(
                      tournament: tournament,
                      categoryId: offer.id,
                      onOpenMatch: _openMatch,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Barra do topo: voltar e o nome da categoria, que abre a folha de troca.
class _Header extends StatelessWidget {
  const _Header({
    required this.offer,
    required this.meta,
    required this.canSwitch,
    required this.onBack,
    required this.onCategory,
  });

  final TournamentCategoryOffer offer;
  final String meta;
  final bool canSwitch;
  final VoidCallback onBack;
  final VoidCallback onCategory;

  @override
  Widget build(BuildContext context) {
    final palette = GroupsDeckPalette.of(context);
    final topInset = MediaQuery.paddingOf(context).top;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, topInset + 8, 20, 8),
      child: Row(
        children: [
          GroupsDeckPressable(
            onTap: onBack,
            semanticLabel: 'Voltar',
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: palette.thumb,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.arrow_back_rounded,
                size: 20,
                color: palette.ink,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: GroupsDeckPressable(
              onTap: canSwitch ? onCategory : null,
              semanticLabel: canSwitch
                  ? 'Categoria ${offer.name}, $meta. Trocar de categoria'
                  : 'Categoria ${offer.name}, $meta',
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            offer.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.soraRegular(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.5,
                              height: 23 / 17,
                              color: palette.ink,
                            ),
                          ),
                        ),
                        if (canSwitch) ...[
                          const SizedBox(width: 4),
                          Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 20,
                            color: palette.ink,
                          ),
                        ],
                      ],
                    ),
                    Text(
                      meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.soraRegular(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        letterSpacing: -0.2,
                        height: 18 / 13,
                        color: palette.soft,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
