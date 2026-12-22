import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/ui/nexa_async_view.dart';
import 'package:nexago_app/core/ui/nexa_icon_square_button.dart';
import 'package:nexago_app/core/ui/nexa_share.dart';
import 'package:nexago_app/core/ui/nexa_skeleton.dart';

import '../../../core/layout/nexa_content_width.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import '../../../core/ui/app_snackbar.dart';
import '../../../core/ui/app_status_views.dart';
import '../../../core/ui/rebuild_at.dart';
import '../../athlete/domain/daily_mission_sync_provider.dart';
import '../../athlete/domain/tournament_access_providers.dart';
import '../domain/tournament_detail_logic.dart';
import '../domain/tournament_detail_model.dart';
import '../data/tournament_inscriptions_repository.dart';
import '../domain/tournament_discovery_providers.dart';
import '../domain/tournament_listing_status.dart';
import '../domain/tournament_detail_tabs_logic.dart';
import '../domain/tournament_match.dart';
import '../domain/tournament_match_card_view_model.dart';
import '../domain/tournament_matches_logic.dart';
import '../domain/tournament_podium_logic.dart';
import 'widgets/tournament_detail/tournament_detail_bottom_bar.dart';
import 'widgets/tournament_detail/tournament_detail_explore_section.dart';
import 'widgets/tournament_detail/tournament_detail_hero.dart';
import 'widgets/tournament_detail/tournament_detail_tournament_info_section.dart';
import 'widgets/tournament_review/tournament_review_cta.dart';
import '../../organizer/domain/tournament_reviews/organizer_tournament_review_providers.dart';
import '../domain/tournament_review_public_logic.dart';
import 'widgets/tournament_review/tournament_public_reviews_section.dart';
import 'widgets/live_stream/tournament_live_stream_section.dart';
import '../../prize_draw/presentation/widgets/prize_draw_tournament_card.dart';
import '../../tournament_voting/presentation/widgets/tournament_voting_card.dart';
import '../../organizer_public_profile/domain/organizer_public_profile_logic.dart';
import '../../organizer_public_profile/domain/organizer_public_profile_models.dart';
import '../../organizer_public_profile/domain/organizer_public_profile_providers.dart';

void _handleTournamentDetailBack(BuildContext context) {
  if (context.canPop()) {
    context.pop();
    return;
  }
  context.go(AppRoutes.tournamentDiscoveryList);
}

class TournamentDetailPage extends ConsumerWidget {
  const TournamentDetailPage({super.key, required this.tournamentId});

  final String tournamentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tournamentAsync = ref.watch(tournamentDetailProvider(tournamentId));
    final topInset = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      body: SafeArea(
        top: false,
        bottom: false,
        child: NexaAsyncView<TournamentDetail?>(
          value: tournamentAsync,
          onRetry: () => ref.invalidate(tournamentDetailProvider(tournamentId)),
          errorTitle: 'Não foi possível carregar',
          errorMessage: 'Não foi possível carregar o torneio.',
          skeleton: NexaReadableInset(
            builder: (context, inset) => Padding(
            padding: EdgeInsets.symmetric(horizontal: inset),
            child: Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.screenH,
              topInset,
              AppSpacing.screenH,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: const [
                SizedBox(height: AppSpacing.lg),
                NexaSkeleton(height: 220, radius: AppRadii.lgAll),
                SizedBox(height: AppSpacing.lg),
                NexaSkeleton(height: 84, radius: AppRadii.lgAll),
                SizedBox(height: AppSpacing.md),
                NexaSkeleton(height: 84, radius: AppRadii.lgAll),
              ],
            ),
          ),
          ),
          ),
          emptyWhen: (t) => t == null,
          empty: AppEmptyView(
            icon: Icons.emoji_events_outlined,
            title: 'Torneio não encontrado',
            subtitle:
                'O torneio pode ter sido removido ou o link está desatualizado.',
            actionLabel: 'Voltar',
            onAction: () => _handleTournamentDetailBack(context),
          ),
          data: (value) {
            final tournament = value!;

            WidgetsBinding.instance.addPostFrameCallback((_) {
              tryAwardExploreTournamentMission(
                ref,
                listingId: 'tournament_$tournamentId',
              );
            });

            final enrollmentAsync = ref.watch(
              tournamentCategoryEnrollmentCountsProvider(tournamentId),
            );
            final enrollmentResolved = enrollmentAsync.hasValue;
            final enrollment =
                enrollmentAsync.valueOrNull ?? const <String, int>{};
            final stats = tournamentDetailStats(
              tournament,
              enrollmentByCategoryId: enrollment,
              enrollmentCountsResolved: enrollmentResolved,
            );
            final organizerName = ref.watch(
              tournamentOrganizerDisplayProvider(tournament.managerId ?? ''),
            );

            final authAsync = ref.watch(authProvider);
            final registrationsAsync = ref.watch(
              tournamentUserRegistrationsByCategoryProvider(tournamentId),
            );
            final waitlistAsync = ref.watch(
              tournamentUserWaitlistByCategoryProvider(tournamentId),
            );
            final registrationsByCategory =
                registrationsAsync.valueOrNull ??
                const <String, UserCategoryRegistration>{};
            final waitlistByCategory =
                waitlistAsync.valueOrNull ?? const <String, bool>{};
            final registrationResolved =
                authAsync.hasValue && registrationsAsync.hasValue;

            final access = ref.watch(tournamentAccessStateProvider);

            return _TournamentDetailContent(
              tournament: tournament,
              stats: stats,
              organizerName: organizerName,
              enrollmentByCategoryId: enrollment,
              enrollmentCountsResolved: enrollmentResolved,
              registrationsByCategoryId: registrationsByCategory,
              waitlistByCategoryId: waitlistByCategory,
              registrationResolved: registrationResolved,
              canAccessTournaments: access.canAccess,
              onRegisterBlocked: () =>
                  _onTournamentRegisterBlocked(context, access),
            );
          },
        ),
      ),
    );
  }

  void _onTournamentRegisterBlocked(
    BuildContext context,
    TournamentAccessState access,
  ) {
    final message = access.snackbarMessage;
    if (message != null) {
      showAppSnackBar(context, message, isError: true);
    }
    if (!access.onboardingCompleted) {
      context.go(AppRoutes.athleteOnboardingWelcome);
    } else {
      context.pushNamed(AppRouteNames.athleteCompleteProfile);
    }
  }
}

class _TournamentDetailContent extends ConsumerStatefulWidget {
  const _TournamentDetailContent({
    required this.tournament,
    required this.stats,
    required this.organizerName,
    required this.enrollmentByCategoryId,
    required this.enrollmentCountsResolved,
    required this.registrationsByCategoryId,
    required this.waitlistByCategoryId,
    required this.registrationResolved,
    required this.canAccessTournaments,
    required this.onRegisterBlocked,
  });

  final TournamentDetail tournament;
  final TournamentDetailStats stats;
  final String organizerName;
  final Map<String, int> enrollmentByCategoryId;
  final bool enrollmentCountsResolved;
  final TournamentUserRegistrationsByCategory registrationsByCategoryId;
  final Map<String, bool> waitlistByCategoryId;
  final bool registrationResolved;
  final bool canAccessTournaments;
  final VoidCallback onRegisterBlocked;

  @override
  ConsumerState<_TournamentDetailContent> createState() =>
      _TournamentDetailContentState();
}

class _TournamentDetailContentState
    extends ConsumerState<_TournamentDetailContent> {
  Future<void> _shareTournament(String name) async {
    await nexaShareText(context, 'Confira o torneio $name no NexaGO!');
  }

  void _openRegistration() {
    if (!widget.canAccessTournaments) {
      widget.onRegisterBlocked();
      return;
    }
    context.pushNamed(
      AppRouteNames.tournamentRegistration,
      pathParameters: {'tournamentId': widget.tournament.id},
    );
  }

  @override
  Widget build(BuildContext context) {
    // Os `watch` ficam aqui, no build do consumer: dentro do builder do
    // [RebuildAt] eles rodariam no ciclo de outro elemento.
    final cards =
        ref
            .watch(tournamentMatchCardsProvider(widget.tournament.id))
            .valueOrNull ??
        const <TournamentMatchCardViewModel>[];
    final matches = cards.map((c) => c.match).toList();
    final teamIdsByCategory =
        ref
            .watch(
              tournamentUserTeamIdsByCategoryProvider(widget.tournament.id),
            )
            .valueOrNull ??
        const <String, String>{};

    // Avaliação pública (spec §5): selo no herói e nota do organizador na linha dele.
    final reviewSummary = ref
        .watch(tournamentReviewSummaryProvider(widget.tournament.id))
        .valueOrNull;
    final managerId = widget.tournament.managerId?.trim() ?? '';
    final organizerReputation = managerId.isEmpty
        ? null
        : ref.watch(organizerReputationProvider(managerId)).valueOrNull;
    // Perfil público do organizador: dá o nome da marca e torna a linha tocável. Sem doc (ou
    // doc só com números, sem `isOrganizer`), segue o nome de antes e a linha não leva a nada.
    final organizerProfile = managerId.isEmpty
        ? null
        : ref.watch(organizerPublicProfileProvider(managerId)).valueOrNull;

    // Abertura agendada: a tela se acerta sozinha na hora marcada — quem está
    // parado aqui esperando as 10:00 vê a barra de inscrição aparecer.
    return RebuildAt(
      instant: widget.tournament.registrationOpensAt,
      builder: (context, now) => _buildContent(
        context,
        now: now,
        cards: cards,
        matches: matches,
        athleteTeamIds: athleteTeamIdsForHighlight(teamIdsByCategory),
        reviewBadge: tournamentReviewBadgeLabel(reviewSummary),
        organizerReputation: organizerReputationLabel(organizerReputation),
        organizerProfile: organizerProfile,
      ),
    );
  }

  void _openOrganizerProfile(String organizerId) {
    context.pushNamed(
      AppRouteNames.organizerPublicProfile,
      pathParameters: {'organizerId': organizerId},
    );
  }

  Widget _buildContent(
    BuildContext context, {
    required DateTime now,
    required List<TournamentMatchCardViewModel> cards,
    required List<TournamentMatch> matches,
    required Set<String> athleteTeamIds,
    required String? reviewBadge,
    required String? organizerReputation,
    required OrganizerPublicProfile? organizerProfile,
  }) {
    // `registrationOpensAt` futuro: o servidor recusa inscrição mesmo com o
    // torneio `open`, então a barra de inscrição também espera a abertura.
    final canRegister =
        canRegisterForTournament(widget.tournament.status) &&
        !tournamentRegistrationNotYetOpen(
          widget.tournament.registrationOpensAt,
          now: now,
        );
    final isAthleteRegistered = widget.registrationsByCategoryId.isNotEmpty;
    // Inscrição incompleta (sem parceiro ou sem pagamento) mantém a barra: ela
    // é a porta de entrada pra continuar o convite pendente, o uniforme e o
    // pagamento. Com uma inscrição já confirmada e paga, a barra some — o
    // acesso passa a ser pela tela "Minha inscrição".
    final hasConfirmedPaidRegistration = widget.registrationsByCategoryId.values
        .any(
          (registration) => registration.isPaid && !registration.partnerPending,
        );
    // Lotado: esconde "Inscrever minha dupla". Quem já tem inscrição
    // incompleta continua vendo a barra ("Minha inscrição").
    // `spotsTotal <= 0` = capacidade ainda indefinida ("Vagas a confirmar") —
    // aí a barra segue disponível.
    final soldOut =
        widget.stats.spotsTotal > 0 &&
        tournamentSpotsRemaining(widget.stats) == 0;
    final showBottomBar =
        canRegister &&
        widget.registrationResolved &&
        !hasConfirmedPaidRegistration &&
        (isAthleteRegistered || !soldOut);
    final topInset = MediaQuery.paddingOf(context).top;
    final spotsSubtitle =
        '${tournamentSpotsRemainingLabel(widget.stats)} · garanta já';

    final isRegistered = isAthleteRegistered || athleteTeamIds.isNotEmpty;
    // O pódio é derivado das partidas que a tela já transmite — nenhuma
    // leitura nova no Firestore.
    final showPodio = tournamentPodiumAvailable(
      status: widget.tournament.status,
      podiums: tournamentPodiumsByCategory(
        categories: widget.tournament.categoryOffers,
        cards: cards,
      ),
      isCancelled: isCancelledListing(widget.tournament.listingStatusRaw),
    );
    final isToday = tournamentIsEventToday(widget.tournament, now);
    // Só partidas DO atleta — `live` é do torneio inteiro e fazia o card
    // "Você joga hoje" aparecer pra qualquer visitante enquanto houvesse
    // jogo em quadra.
    final myDayMatches = myTournamentDayTimeline(
      matches,
      athleteTeamIds,
      now,
      tournamentRunningToday: isToday,
    );
    final hasMyMatchToday = myDayMatches.isNotEmpty;
    final myLiveNow = myDayMatches.any((m) => m.isInProgress);

    return Column(
      children: [
        SizedBox(height: topInset + AppSpacing.xs),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.screenH,
            0,
          ),
          child: Row(
            children: [
              NexaIconSquareButton(
                icon: Icons.arrow_back_rounded,
                onTap: () => _handleTournamentDetailBack(context),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isToday
                          ? '${widget.tournament.name} — hoje'
                          : widget.tournament.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.titleM.copyWith(
                        color: context.themeColors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      tournamentDetailHeroMeta(widget.tournament, now),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.monoMeta.copyWith(
                        color: context.themeColors.onSurfaceMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              NexaIconSquareButton(
                icon: Icons.ios_share_rounded,
                onTap: () => _shareTournament(widget.tournament.name),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Expanded(
          // Sem `Clip.none`: o hero mora dentro da lista e, sem recorte, ele
          // pintava por cima da barra de título acima (o nome do torneio
          // invadia a barra de status e o botão de compartilhar sumia atrás
          // do card de prêmio). Aqui o hero já entra com `topInset: 0`, então
          // não há sangria para preservar.
          child: CustomScrollView(
            // No tablet a capa e as seções ficam numa coluna de até 720: a
            // capa (altura fixa) esticada na largura toda cortaria o topo e o
            // pé da arte. No celular nada muda.
            slivers: [
              for (final sliver in [
                SliverToBoxAdapter(
                  child: TournamentDetailHero(
                    tournament: widget.tournament,
                    stats: widget.stats,
                    topInset: 0,
                    toolbar: const SizedBox.shrink(),
                    reviewBadge: reviewBadge,
                  ),
                ),
                SliverToBoxAdapter(
                  child: TournamentLiveStreamSection(
                    tournament: widget.tournament,
                  ),
                ),
                SliverToBoxAdapter(
                  child: PrizeDrawTournamentCard(
                    tournamentId: widget.tournament.id,
                  ),
                ),
                // Votação do destaque (A1): sem votação, some sem altura.
                SliverToBoxAdapter(
                  child: TournamentVotingCard(
                    tournamentId: widget.tournament.id,
                    categoryNames: {
                      for (final c in widget.tournament.categoryOffers)
                        c.id: c.name,
                    },
                  ),
                ),
                SliverToBoxAdapter(
                  child: TournamentDetailExploreSection(
                    tournament: widget.tournament,
                    stats: widget.stats,
                    showHoje: hasMyMatchToday,
                    liveNow: myLiveNow,
                    showMinhaInscricao: isRegistered,
                    palpitesEnabled: tournamentHasDefinedMatchups(matches),
                    showPodio: showPodio,
                    showEquipesInscritas:
                        widget.tournament.enrolledTeamsVisible,
                    onOpenPodio: () => context.pushNamed(
                      AppRouteNames.tournamentPodium,
                      pathParameters: {'tournamentId': widget.tournament.id},
                    ),
                    onOpenHoje: () => context.pushNamed(
                      AppRouteNames.tournamentFocus,
                      pathParameters: {'tournamentId': widget.tournament.id},
                    ),
                    onOpenCategorias: () => context.pushNamed(
                      AppRouteNames.tournamentCategories,
                      pathParameters: {'tournamentId': widget.tournament.id},
                    ),
                    onOpenAtletasInscritos: () => context.pushNamed(
                      AppRouteNames.tournamentEnrolledAthletes,
                      pathParameters: {'tournamentId': widget.tournament.id},
                    ),
                    onOpenMinhaInscricao: () => context.pushNamed(
                      AppRouteNames.tournamentMyRegistration,
                      pathParameters: {'tournamentId': widget.tournament.id},
                    ),
                    onOpenPalpites: () => context.pushNamed(
                      AppRouteNames.tournamentPredictions,
                      pathParameters: {'tournamentId': widget.tournament.id},
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: TournamentReviewCta(
                    tournamentId: widget.tournament.id,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                  ),
                ),
                SliverToBoxAdapter(
                  child: TournamentPublicReviewsSection(
                    tournamentId: widget.tournament.id,
                  ),
                ),
                SliverToBoxAdapter(
                  child: TournamentDetailTournamentInfoSection(
                    tournament: widget.tournament,
                    organizerName: organizerDisplayNameFor(
                      organizerProfile,
                      fallback: widget.organizerName,
                    ),
                    stats: widget.stats,
                    organizerReputation: organizerReputation,
                    organizerLogoUrl: organizerProfile?.isDisplayable == true
                        ? organizerProfile!.logoUrl
                        : null,
                    onOrganizerTap: organizerProfile?.isDisplayable == true
                        ? () => _openOrganizerProfile(organizerProfile!.uid)
                        : null,
                  ),
                ),
                const SliverPadding(padding: EdgeInsets.only(bottom: 50)),
              ])
                SliverNexaContentWidth(sliver: sliver),
            ],
          ),
        ),
        if (showBottomBar)
          TournamentDetailBottomBar(
            enabled: true,
            priceLabel: widget.tournament.priceLabel,
            spotsSubtitle: isAthleteRegistered
                ? 'acompanhe sua inscrição'
                : spotsSubtitle,
            ctaLabel: isAthleteRegistered
                ? 'Minha inscrição'
                : 'Inscrever minha dupla',
            onPressed: _openRegistration,
          ),
      ],
    );
  }
}
