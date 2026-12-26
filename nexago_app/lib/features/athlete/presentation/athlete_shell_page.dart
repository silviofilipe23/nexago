import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_providers.dart';
import '../../../core/layout/nexa_bottom_nav_bar.dart';
import '../../../core/layout/nexa_shell_scaffold.dart';
import '../../../core/layout/shell_tab_bar_collapse.dart';
import '../../app_news/presentation/app_news_stories_announcer.dart';
import '../../store/application/store_providers.dart';
import '../../store/presentation/store_page.dart';
import '../domain/athlete_shell_providers.dart';
import '../domain/daily_mission_sync_provider.dart';
import '../domain/gamification_models.dart';
import '../domain/gamification_providers.dart';
import '../domain/sand_rank/sand_rank_models.dart';
import '../domain/sand_rank/sand_rank_providers.dart';
import 'jogar/jogar_tab_page.dart';
import 'sand_rank/widgets/sand_rank_promotion_sheet.dart';
import 'widgets/athlete_home/athlete_home_tour.dart';
import 'widgets/gamification_feedback_sheet.dart';
import 'athlete_agenda_page.dart';
import 'athlete_community_page.dart';
import 'athlete_home_page.dart';
import 'widgets/athlete_account/athlete_account_stage.dart';
import '../../tournaments/presentation/tournament_discovery_page.dart'
    show TournamentDiscoveryPage;
import '../../tournaments/presentation/widgets/tournament_invite_accept_coordinator.dart';
import '../../tournaments/presentation/focus/focus_day_announcer.dart';
import '../../tournaments/presentation/widgets/tournament_invite_announcer.dart';

/// Container principal do atleta com [BottomNavigationBar] e [IndexedStack].
///
/// A última aba é a Loja quando `appConfig/store.enabled` está ligado e a
/// Comunidade quando não está (ela segue pela Home → `/comunidade`).
class AthleteShellPage extends ConsumerStatefulWidget {
  const AthleteShellPage({
    super.key,
    this.initialIndex = 0,
    this.openCourts = false,
  });

  final int initialIndex;

  /// Abre a aba Jogar já no mapa de quadras (link antigo `?tab=reservar`).
  final bool openCourts;

  @override
  ConsumerState<AthleteShellPage> createState() => _AthleteShellPageState();
}

class _AthleteShellPageState extends ConsumerState<AthleteShellPage> {
  late int _index;
  bool _promotionSheetOpen = false;

  /// A Loja só é montada na primeira visita: no `IndexedStack` ela abriria o
  /// listener do catálogo e registraria "vitrine vista" a cada abertura do app.
  bool _storeVisited = false;

  /// Início, Agenda, Jogar, Competir e Loja (ou Comunidade).
  static const _tabCount = 5;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, _tabCount - 1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.openCourts) {
        ref.read(jogarTabViewProvider.notifier).state = JogarTabView.courts;
      }
      ref.read(athleteShellTabIndexProvider.notifier).state = _index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scrollRegistry = ref.watch(athleteShellScrollRegistryProvider);
    final storeTab = ref.watch(storeEnabledProvider);
    // Só cresce (nunca volta a false): marcar aqui cobre toque, Home e
    // `initialIndex` sem espalhar o estado.
    _storeVisited =
        _storeVisited || (storeTab && _index == athleteShellStoreTabIndex);

    ref.listen<int>(athleteShellTabIndexProvider, (previous, next) {
      if (next != _index && next >= 0 && next < _tabCount) {
        setState(() => _index = next);
      }
    });

    ref.watch(dailyMissionSyncProvider);

    ref.listen<GamificationFeedback?>(dailyMissionFeedbackProvider, (
      previous,
      next,
    ) {
      if (next == null || next.xpGained <= 0) return;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await showGamificationFeedbackSheet(context, feedback: next);
        if (!mounted) return;
        ref.read(dailyMissionFeedbackProvider.notifier).state = null;
      });
    });

    // Celebração de promoção de elo — dispara para recompensas ainda não
    // vistas (qualquer fonte de XP, incluindo retroativas do backfill).
    final sandRankEnabled =
        ref.watch(sandRankEnabledProvider).valueOrNull ?? false;
    ref.listen<List<UserSandRankReward>>(unseenSandRankRewardsProvider, (
      previous,
      next,
    ) {
      if (!sandRankEnabled || next.isEmpty || _promotionSheetOpen) return;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted || _promotionSheetOpen) return;
        _promotionSheetOpen = true;
        try {
          await showSandRankPromotionSheet(context, unseenRewards: next);
          if (!mounted) return;
          final userId = ref.read(authProvider).valueOrNull?.uid;
          if (userId != null && userId.isNotEmpty) {
            await ref.read(gamificationServiceProvider).markRankRewardsSeen(
                  userId: userId,
                  rewardIds:
                      next.map((r) => r.rewardId).toList(growable: false),
                );
          }
        } finally {
          _promotionSheetOpen = false;
        }
      });
    });

    return TournamentInviteAcceptCoordinator(
      child: TournamentInviteAnnouncer(
        child: FocusDayAnnouncer(
          child: AppNewsStoriesAnnouncer(
            child: AthleteHomeTourAnnouncer(
              // A Central da conta abre por cima: a casca recua atrás dela.
              child: AccountCentralStage(
                child: NexaShellScaffold(
                  extendBody: true,
                  backgroundColor: theme.colorScheme.surfaceContainerLowest,
                  body: ShellTabBarCollapseListener(
                    controller: scrollRegistry.tabBarCollapse,
                    child: IndexedStack(
                      index: _index,
                      children: [
                        const AthleteHomePage(),
                        const AthleteAgendaPage(),
                        const JogarTabPage(),
                        const TournamentDiscoveryPage(),
                        if (!storeTab)
                          const AthleteCommunityPage()
                        else if (_storeVisited)
                          StorePage(
                            tabScrollController: scrollRegistry
                                .controllerFor(athleteShellStoreTabIndex),
                          )
                        else
                          const SizedBox.shrink(),
                      ],
                    ),
                  ),
                  bottomNavigationBar: ListenableBuilder(
                    listenable: scrollRegistry.tabBarCollapse,
                    builder: (context, _) => NexaBottomNavBar(
                      // O tour da Início recorta a cápsula exata (e as fatias
                      // de cada aba dentro dela).
                      capsuleBuilder: (capsule) => AthleteHomeTourAnchor(
                        target: AthleteHomeTourTarget.navBar,
                        child: capsule,
                      ),
                      collapseProgress: scrollRegistry.tabBarCollapse.progress,
                      isScrolling: scrollRegistry.tabBarCollapse.isScrolling,
                      currentIndex: _index,
                      onTap: (i) {
                        // Tocar de novo em Jogar volta do mapa para o hub, como
                        // a rolagem ao topo das outras abas.
                        if (i == athleteShellJogarTabIndex && i == _index) {
                          ref.read(jogarTabViewProvider.notifier).state =
                              JogarTabView.hub;
                        }
                        ref.read(athleteShellTabIndexProvider.notifier).state =
                            i;
                        setState(() => _index = i);
                        scrollRegistry.tabBarCollapse.expand();
                        ref
                            .read(athleteShellScrollRegistryProvider)
                            .scrollToTop(i);
                      },
                      items: [
                        const NexaBottomNavItem(
                          label: 'Início',
                          icon: Icons.home_outlined,
                          selectedIcon: Icons.home,
                          sfSymbol: 'house',
                          selectedSfSymbol: 'house.fill',
                        ),
                        const NexaBottomNavItem(
                          label: 'Agenda',
                          icon: Icons.calendar_today_outlined,
                          selectedIcon: Icons.calendar_today,
                          sfSymbol: 'calendar',
                          selectedSfSymbol: 'calendar',
                        ),
                        const NexaBottomNavItem(
                          label: 'Jogar',
                          icon: Icons.stadium_outlined,
                          selectedIcon: Icons.stadium,
                          sfSymbol: 'sportscourt',
                          selectedSfSymbol: 'sportscourt.fill',
                        ),
                        const NexaBottomNavItem(
                          label: 'Hub',
                          icon: Icons.emoji_events_outlined,
                          selectedIcon: Icons.emoji_events,
                          sfSymbol: 'trophy',
                          selectedSfSymbol: 'trophy.fill',
                        ),
                        if (storeTab)
                          const NexaBottomNavItem(
                            label: 'Loja',
                            icon: Icons.shopping_bag_outlined,
                            selectedIcon: Icons.shopping_bag,
                            sfSymbol: 'bag',
                            selectedSfSymbol: 'bag.fill',
                          )
                        else
                          const NexaBottomNavItem(
                            label: 'Comunidade',
                            icon: Icons.diversity_2_outlined,
                            selectedIcon: Icons.diversity_2_rounded,
                            sfSymbol: 'person.2',
                            selectedSfSymbol: 'person.2.fill',
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
