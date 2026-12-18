import 'package:flutter/material.dart';
import 'package:nexago_app/core/layout/nexa_content_width.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/app_mobile_role.dart';
import '../../../core/auth/active_role_providers.dart';
import '../../../core/layout/nexa_bottom_nav_bar.dart';
import '../../../core/layout/nexa_page_header.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../arena/domain/arena_access_provider.dart';
import '../../athlete/domain/tournament_access_providers.dart';
import '../../athlete/domain/athlete_shell_providers.dart';
import '../../athlete/presentation/widgets/tournament_access_banner.dart';
import '../../benefits_club/presentation/widgets/benefits_club_hub_card.dart';
import '../../ladder/presentation/widgets/ladder_hub_card.dart';
import '../../raffle/presentation/widgets/raffle_hub_card.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'widgets/compete_hub/compete_hub_live_cards.dart';
import 'widgets/compete_hub/compete_hub_menu_card.dart';
import 'widgets/compete_hub/compete_hub_shell_app_bar.dart';
import 'widgets/compete_hub/compete_hub_wide_card.dart';
import '../../athlete/presentation/widgets/athlete_home/athlete_account_sheet.dart';
import '../../athlete/presentation/widgets/athlete_home/athlete_home_tour.dart';

/// Respiro entre os cards do grid, nos dois eixos.
const double _gridGap = AppSpacing.md;

/// Aba Competir — menu de navegação no padrão do painel do portal web:
/// grid de seis cards com arte (Torneios e ligas, Ranking, Equipes, Atletas,
/// Aulas e treinos, Blog), o card do Clube de Vantagens (só com a flag ou
/// para quem testa) e o card largo de Organizadores. O conteúdo
/// em destaque (carrossel de competições, convites) mora na Home.
class TournamentDiscoveryPage extends ConsumerWidget {
  const TournamentDiscoveryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(tournamentAccessStateProvider);
    final arenaPanelAsync = ref.watch(arenaPanelAccessProvider);
    final activeRole = ref.watch(activeMobileRoleProvider);
    final showArenaPanelShortcut = arenaPanelAsync.maybeWhen(
      data: (allowed) => allowed && activeRole == AppMobileRole.arena,
      orElse: () => false,
    );
    final bottomClearance = nexaBottomNavBarHeight(context) +
        MediaQuery.viewPaddingOf(context).bottom +
        16;

    return SafeArea(
      top: false,
      bottom: false,
      child: ColoredBox(
        color: context.themeColors.canvas,
        child: NexaReadableInset(
          builder: (_, inset) => Padding(
            padding: EdgeInsets.symmetric(horizontal: inset),
            child: NexaPageHeader(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenH,
                0,
                AppSpacing.screenH,
                12,
              ),
              header: CompeteHubHeader(
                leading: const AthleteAccountButton(origin: 'hub'),
                trailingActions: showArenaPanelShortcut
                    ? [
                        const SizedBox(width: 8),
                        CompeteHubAppBarIconButton(
                          icon: Icons.admin_panel_settings_outlined,
                          onTap: () => context.push(AppRoutes.arenaDashboard),
                          tooltip: 'Painel da arena',
                        ),
                      ]
                    : const [],
              ),
              child: CustomScrollView(
                controller: ref
                    .watch(athleteShellScrollRegistryProvider)
                    .controllerFor(athleteShellCompeteTabIndex),
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.screenH,
                      AppSpacing.xs,
                      AppSpacing.screenH,
                      bottomClearance,
                    ),
                    sliver: SliverList.list(
                      children: [
                        if (!access.canAccess) ...[
                          TournamentAccessBanner(
                            onboardingCompleted: access.onboardingCompleted,
                            blockMessage: access.blockMessage,
                            missingStepTitles: access.missingStepTitles,
                          ),
                          const SizedBox(height: AppSpacing.lg),
                        ],
                        Row(
                          children: [
                            Expanded(
                              child: AthleteHomeTourAnchor(
                                target: AthleteHomeTourTarget.tournaments,
                                child: CompeteHubTournamentsCard(
                                  onTap: () => context.pushNamed(
                                    AppRouteNames.tournamentDiscoveryList,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: _gridGap),
                            Expanded(
                              child: AthleteHomeTourAnchor(
                                target: AthleteHomeTourTarget.ranking,
                                child: CompeteHubRankingCard(
                                  onTap: () => context
                                      .pushNamed(AppRouteNames.athleteRanking),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: _gridGap),
                        Row(
                          children: [
                            Expanded(
                              child: CompeteHubMenuCard(
                                imageAsset: CompeteHubArt.teams,
                                title: 'Equipes',
                                description: 'Equipes perto de você',
                                onTap: () => context
                                    .pushNamed(AppRouteNames.teamDiscover),
                              ),
                            ),
                            const SizedBox(width: _gridGap),
                            Expanded(
                              child: CompeteHubMenuCard(
                                imageAsset: CompeteHubArt.athletes,
                                title: 'Atletas',
                                description: 'Encontre jogadores da comunidade',
                                onTap: () => context
                                    .pushNamed(AppRouteNames.athleteDiscover),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: _gridGap),
                        Row(
                          children: [
                            Expanded(
                              child: CompeteHubMenuCard(
                                key: const Key('compete-hub-classes'),
                                imageAsset: CompeteHubArt.classes,
                                badge: 'NOVO',
                                title: 'Aulas e treinos',
                                description: 'Arenas, CTs e professores',
                                onTap: () => context
                                    .pushNamed(AppRouteNames.classDirectory),
                              ),
                            ),
                            const SizedBox(width: _gridGap),
                            Expanded(
                              child: AthleteHomeTourAnchor(
                                target: AthleteHomeTourTarget.blog,
                                child: CompeteHubMenuCard(
                                  key: const Key('compete-hub-blog'),
                                  imageAsset: CompeteHubArt.blog,
                                  badge: 'NOVO',
                                  title: 'Blog',
                                  description:
                                      'Notícias, dicas de treino e regras do jogo',
                                  onTap: () =>
                                      context.pushNamed(AppRouteNames.blog),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: _gridGap),
                        // Só ocupa espaço quando aparece (flag ou quem testa).
                        const BenefitsClubHubCard(bottomGap: _gridGap),
                        // Só aparece com sorteio nexaGO aberto a inscrição.
                        const RaffleHubCard(bottomGap: _gridGap),
                        const LadderHubCard(bottomGap: _gridGap),
                        CompeteHubWideCard(
                          icon: Icons.storefront_outlined,
                          title: 'Organizadores',
                          description: 'Siga e saiba quando abrem inscrições',
                          onTap: () => context
                              .pushNamed(AppRouteNames.organizersDirectory),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
