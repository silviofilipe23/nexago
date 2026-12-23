import 'package:flutter/material.dart';
import 'package:nexago_app/core/layout/nexa_content_width.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/ui/nexa_async_view.dart';
import 'package:nexago_app/core/ui/nexa_icon_square_button.dart';
import 'package:nexago_app/core/ui/nexa_segmented_control.dart';
import '../../../core/ui/app_status_views.dart';
import '../data/tournament_inscriptions_repository.dart';
import '../domain/double_elimination_bracket_layout.dart';
import '../domain/kob/kob_phases_view.dart';
import '../domain/tournament_category_key.dart';
import '../domain/tournament_detail_model.dart';
import '../domain/tournament_match.dart';
import '../domain/tournament_match_card_view_model.dart';
import '../domain/tournament_match_sequence_logic.dart';
import '../domain/tournament_matches_logic.dart';
import 'widgets/bracket/double_elimination_bracket_canvas.dart';
import 'widgets/tournament_detail/tournament_match_sequence_list.dart';
import 'widgets/tournament_detail/tournament_matches_filter_toggle.dart';
import '../domain/tournament_detail_tabs_logic.dart';
import '../domain/tournament_discovery_providers.dart';
import 'widgets/tournament_detail/tournament_detail_bracket_tab.dart';
import 'widgets/tournament_detail/tournament_detail_groups_tab.dart';
import 'widgets/kob/kob_phases_panel.dart';
import 'widgets/kob/kob_standings_panel.dart';
import 'widgets/tournament_match_card.dart';

/// Casca da categoria (paridade com o portal web): nome e meta da categoria
/// vivem na barra do topo, ao lado do voltar; abaixo fica o segmentado
/// Partidas/Grupos/Chave — a mesma categoria vista de três ângulos adaptativos.
class TournamentCategoryViewPage extends ConsumerStatefulWidget {
  const TournamentCategoryViewPage({
    super.key,
    required this.tournamentId,
    required this.categoryId,
  });

  final String tournamentId;
  final String categoryId;

  @override
  ConsumerState<TournamentCategoryViewPage> createState() =>
      _TournamentCategoryViewPageState();
}

class _TournamentCategoryViewPageState
    extends ConsumerState<TournamentCategoryViewPage> {
  /// Segmento escolhido; `null` = seguir a default (jogos quando existem).
  TournamentCategoryView? _selected;
  late String _categoryId = widget.categoryId;
  TournamentMatchesFilter _filter = TournamentMatchesFilter.all;

  /// Sem novo filtro por categoria: a lista já vem só com as partidas dela, e
  /// no torneio legado o `categoryId` gravado é o nome, não o id.
  static const _anyCategoryKey = '';

  /// Fase selecionada nos chips da Chave (`null` = tudo).
  String? _bracketRound;

  /// Partidas com os mesmos filtros da lista da Chave: Todas/Minhas +
  /// chips de fase (Grupos e rodadas do mata-mata).
  Widget _buildMatchesView({
    required List<TournamentMatchCardViewModel> categoryCards,
    required List<TournamentMatch> categoryMatches,
    required Set<String> athleteTeamIds,
    required bool isRegistered,
  }) {
    final pool = poolMatchesForCategory(categoryMatches, _anyCategoryKey);
    final bracket = bracketMatchesForCategory(categoryMatches, _anyCategoryKey);
    final knockoutGroups = groupBracketMatchesByRound(bracket);
    final roundLabels = [for (final g in knockoutGroups) g.roundLabel];
    final showGroupsChip = pool.isNotEmpty;
    const groupsKey = TournamentDetailBracketTab.groupsRoundKey;
    final round = _bracketRound != null &&
            (_bracketRound == groupsKey && showGroupsChip ||
                roundLabels.contains(_bracketRound))
        ? _bracketRound
        : null;

    final allowedIds = <String>{
      if (round == null)
        for (final c in categoryCards) c.match.id
      else if (round == groupsKey)
        for (final m in pool) m.id
      else
        for (final g in knockoutGroups)
          if (g.roundLabel == round)
            for (final m in g.matches) m.id,
    };
    var cards = [
      for (final c in categoryCards)
        if (allowedIds.contains(c.match.id)) c,
    ];
    if (_filter == TournamentMatchesFilter.mine) {
      cards = [
        for (final c in cards)
          if (matchSideOfAnyTeam(c.match, athleteTeamIds) != null) c,
      ];
    }

    cards.sort((a, b) => compareMatchSequence(a.match, b.match));

    // Abre no jogo atual da sequência: com o torneio no jogo 30, o atleta não
    // rola desde o jogo 1.
    return TournamentMatchSequenceList(
      cards: cards,
      cardBuilder: (card) => TournamentMatchCard(
        viewModel: card,
        onTap: () => _openMatchDetail(card.match.id),
      ),
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isRegistered)
            TournamentMatchesFilterToggle(
              value: _filter,
              onChanged: (f) => setState(() => _filter = f),
            ),
          if (showGroupsChip || roundLabels.length > 1)
            BracketPhaseChips(
              showGroups: showGroupsChip,
              roundLabels: roundLabels,
              selected: round,
              onChanged: (r) => setState(() => _bracketRound = r),
            ),
        ],
      ),
    );
  }

  void _openMatchDetail(String matchId) {
    final id = matchId.trim();
    if (id.isEmpty) return;
    context.pushNamed(
      AppRouteNames.athleteMatchDetail,
      pathParameters: {'matchId': id},
      queryParameters: {AppRoutes.matchDetailFromTournamentQuery: '1'},
    );
  }

  @override
  Widget build(BuildContext context) {
    final tournamentAsync =
        ref.watch(tournamentDetailProvider(widget.tournamentId));
    final colors = context.themeColors;
    final topInset = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: colors.canvas,
      body: NexaReadableInset(
        builder: (_, inset) => Padding(
          padding: EdgeInsets.symmetric(horizontal: inset),
          child: NexaAsyncView<TournamentDetail?>(
            value: tournamentAsync,
            onRetry: () =>
                ref.invalidate(tournamentDetailProvider(widget.tournamentId)),
            skeleton: const Center(
              child: CircularProgressIndicator(color: AppColors.brand),
            ),
            emptyWhen: (t) =>
                t == null || !t.categoryOffers.any((o) => o.id == _categoryId),
            empty: AppEmptyView(
              icon: Icons.grid_view_rounded,
              title: 'Categoria não encontrada',
              subtitle: 'A categoria pode ter sido removida do torneio.',
              actionLabel: 'Voltar',
              onAction: () => context.pop(),
            ),
            data: (value) {
              final tournament = value!;
              final offer = tournament.categoryOffers
                  .firstWhere((o) => o.id == _categoryId);

              final matches = ref
                      .watch(tournamentMatchCardsProvider(tournament.id))
                      .valueOrNull ??
                  const [];
              final categoryCards = matches
                  .where(
                    (c) =>
                        offerForCategoryKey(
                          tournament.categoryOffers,
                          c.match.categoryId,
                        )?.id ==
                        _categoryId,
                  )
                  .toList();
              final cardsById = {for (final c in matches) c.match.id: c};
              final teamIdsByCategory = ref
                      .watch(
                        tournamentUserTeamIdsByCategoryProvider(tournament.id),
                      )
                      .valueOrNull ??
                  const <String, String>{};
              final athleteTeamIds =
                  athleteTeamIdsForHighlight(teamIdsByCategory);
              final registrations = ref
                      .watch(
                        tournamentUserRegistrationsByCategoryProvider(
                          tournament.id,
                        ),
                      )
                      .valueOrNull ??
                  const <String, UserCategoryRegistration>{};
              final isRegistered =
                  athleteTeamIds.isNotEmpty || registrations.isNotEmpty;
              final categoryMatchList = [
                for (final c in categoryCards) c.match
              ];
              final bracketMatches =
                  bracketMatchesForCategory(categoryMatchList, _anyCategoryKey);
              final hasGroups = categoryCards.any((c) => c.match.isGroupMatch);
              final groupsComplete =
                  categoryGroupStageComplete(categoryMatchList);
              final views = visibleCategoryViews(
                hasMatches: categoryCards.isNotEmpty,
                hasGroups: hasGroups,
                groupsComplete: groupsComplete,
                hasBracket: bracketMatches.isNotEmpty,
                isKingOfBeach: offer.isKingOfBeach,
              );
              final preferBracket =
                  hasGroups && (groupsComplete || bracketMatches.isNotEmpty);
              final selected = _selected != null && views.contains(_selected)
                  ? _selected!
                  : defaultCategoryView(
                      views,
                      preferBracket: preferBracket,
                      isKobFinalSet: kobFinalHasLineup(categoryMatchList),
                    );

              final metaParts = [
                offer.formatLabel,
                if (offer.level.trim().isNotEmpty) offer.level,
                '${offer.maxTeams > 0 ? offer.maxTeams : offer.spotsTotal} '
                    '${offer.unitLabel}',
              ];

              return Column(
                children: [
                  SizedBox(height: topInset + AppSpacing.xs),
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                    child: Row(
                      children: [
                        NexaIconSquareButton(
                          icon: Icons.arrow_back_rounded,
                          onTap: () => context.pop(),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                offer.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.titleM
                                    .copyWith(color: colors.onSurface),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                metaParts.join(' · ').toUpperCase(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.monoMeta
                                    .copyWith(color: colors.onSurfaceMuted),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenH,
                      AppSpacing.md,
                      AppSpacing.screenH,
                      AppSpacing.md,
                    ),
                    child: NexaSegmentedControl<TournamentCategoryView>(
                      segments: [
                        for (final view in views)
                          NexaSegment(value: view, label: view.label),
                      ],
                      selected: selected,
                      onChanged: (view) => setState(() => _selected = view),
                    ),
                  ),
                  Expanded(
                    child: switch (selected) {
                      TournamentCategoryView.partidas => _buildMatchesView(
                          categoryCards: categoryCards,
                          categoryMatches: categoryMatchList,
                          athleteTeamIds: athleteTeamIds,
                          isRegistered: isRegistered,
                        ),
                      TournamentCategoryView.grupos =>
                        TournamentDetailGroupsTab(
                          tournament: tournament,
                          categoryId: _categoryId,
                          filter: _filter,
                          showCategoryChips: false,
                          onCategorySelected: (id) =>
                              setState(() => _categoryId = id),
                          onFilterChanged: (f) => setState(() => _filter = f),
                        ),
                      TournamentCategoryView.tabela => KobStandingsPanel(
                          offer: offer,
                          categoryCards: categoryCards,
                          athleteTeamIds: athleteTeamIds,
                        ),
                      TournamentCategoryView.fases => KobPhasesPanel(
                          offer: offer,
                          categoryCards: categoryCards,
                          athleteTeamIds: athleteTeamIds,
                          onOpenMatch: _openMatchDetail,
                        ),
                      // Chave = bracket navegável: canvas com chips de fase e
                      // arrasto livre (a lista com filtros vive em Partidas).
                      TournamentCategoryView.chave => bracketMatches.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.all(AppSpacing.xxl),
                              child: Text(
                                'A chave aparece aqui assim que o organizador '
                                'sortear o mata-mata.',
                                textAlign: TextAlign.center,
                                style: AppTypography.bodyM
                                    .copyWith(color: colors.onSurfaceMuted),
                              ),
                            )
                          : DoubleEliminationBracketCanvas(
                              layout: buildDoubleEliminationBracketLayout(
                                bracketMatches,
                              ),
                              cardsById: cardsById,
                              athleteTeamIds: athleteTeamIds,
                              onMatchTap: _openMatchDetail,
                            ),
                    },
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
