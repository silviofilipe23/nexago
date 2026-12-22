import 'package:nexago_app/core/ui/app_status_views.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:nexago_app/core/layout/nexa_bottom_nav_bar.dart';
import 'package:nexago_app/core/layout/nexa_shell_scaffold.dart';
import 'package:nexago_app/core/layout/shell_tab_bar_collapse.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/core/ui/app_snackbar.dart';
import 'package:nexago_app/core/ui/fade_slide_in.dart';
import '../../../core/formatting/app_currency_format.dart';

import '../../auth/presentation/role_selection_page.dart';
import '../domain/tournament_create/tournament_create_draft.dart';
import '../domain/tournament_create/tournament_create_providers.dart';
import '../domain/league_create/league_create_draft.dart';
import '../domain/league_create/league_create_providers.dart';
import '../domain/league_stage_create/league_stage_create_draft.dart';
import '../domain/league_stage_create/league_stage_create_providers.dart';
import 'home/organizer_event_card_parts.dart';
import 'home/organizer_event_tablet_card.dart';
import 'home/organizer_home_events.dart';
import 'home/organizer_home_tablet_layout.dart';
import 'league_create/league_create_navigation.dart';
import 'league_create/sheets/organizer_league_actions_sheet.dart';
import 'league_stage_create/league_stage_create_navigation.dart';
import 'tournament_create/tournament_create_navigation.dart';
import 'sheets/organizer_settings_sheet.dart';
import 'staff/my_staff_tournaments_section.dart';
import 'package:nexago_app/core/layout/nexa_content_width.dart';

class OrganizerHomePage extends ConsumerStatefulWidget {
  const OrganizerHomePage({super.key});

  @override
  ConsumerState<OrganizerHomePage> createState() => _OrganizerHomePageState();
}

class _OrganizerHomePageState extends ConsumerState<OrganizerHomePage> {
  OrganizerEventFilter _filter = OrganizerEventFilter.all;
  int _bottomNavIndex = 0;
  final _tabBarCollapse = ShellTabBarCollapseController();

  /// Busca do layout de tablet. No celular não há campo, então ela só
  /// filtra quando o layout de tablet está na tela.
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _tabBarCollapse.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(tournamentCreateWizardProvider.notifier).tryRestoreFromLocal();
      ref.read(leagueCreateWizardProvider.notifier).tryRestoreFromLocal();
      ref
          .read(leagueStageCreateWizardProvider.notifier)
          .tryRestoreAnyFromLocal();
    });
  }

  Future<void> _startCreate() async {
    final hasLocal = ref.read(hasMeaningfulLocalWizardSessionProvider);
    if (hasLocal) {
      final startFresh = await confirmStartFreshWizard(context);
      if (!mounted || startFresh == null) return;
      if (startFresh) {
        await ref
            .read(tournamentCreateWizardProvider.notifier)
            .discardSession();
      } else {
        final step = ref.read(tournamentCreateCurrentStepProvider);
        context.pushNamed(routeNameForCreateStep(step));
        return;
      }
    }
    context.pushNamed(AppRouteNames.organizerCreate);
  }

  Future<void> _continueFirestoreDraft(String tournamentId) async {
    try {
      await ref
          .read(tournamentCreateWizardProvider.notifier)
          .loadFirestoreDraft(tournamentId);
      if (!mounted) return;
      final step = ref.read(tournamentCreateCurrentStepProvider);
      context.goNamed(routeNameForCreateStep(step));
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, 'Erro ao abrir rascunho: $e', isError: true);
      }
    }
  }

  Future<void> _continueLeagueFirestoreDraft(String leagueId) async {
    try {
      await ref
          .read(leagueCreateWizardProvider.notifier)
          .loadFirestoreDraft(leagueId);
      if (!mounted) return;
      final step = ref.read(leagueCreateCurrentStepProvider);
      context.goNamed(routeNameForLeagueCreateStep(step));
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, 'Erro ao abrir rascunho: $e', isError: true);
      }
    }
  }

  List<Map<String, dynamic>> _mergeEvents(
    List<Map<String, dynamic>> tournaments,
    List<Map<String, dynamic>> leagues,
  ) {
    final merged = <Map<String, dynamic>>[
      ...tournaments.map((t) => {...t, '_kind': 'tournament'}),
      ...leagues.map((l) => {...l, '_kind': 'league'}),
    ];
    merged.sort((a, b) {
      final aTs = a['updatedAt'];
      final bTs = b['updatedAt'];
      if (aTs is Timestamp && bTs is Timestamp) {
        return bTs.compareTo(aTs);
      }
      return 0;
    });
    return merged;
  }

  static String? _eventId(Map<String, dynamic> event) {
    final id = (event['id'] as String?)?.trim();
    return id == null || id.isEmpty ? null : id;
  }

  /// Botão principal do card: continua o rascunho ou abre o evento.
  void _openEvent(Map<String, dynamic> event) {
    final id = _eventId(event);
    if (id == null) return;
    final isLeagueDoc = event['_kind'] == 'league';
    if (isOrganizerEventDraft(event)) {
      if (isLeagueDoc) {
        _continueLeagueFirestoreDraft(id);
      } else {
        _continueFirestoreDraft(id);
      }
      return;
    }
    if (isLeagueDoc) {
      context.pushNamed(
        AppRouteNames.leagueDetail,
        pathParameters: {'leagueId': id},
      );
      return;
    }
    context.pushNamed(
      AppRouteNames.organizerTournamentDetail,
      pathParameters: {'tournamentId': id},
    );
  }

  /// Botão "…" do card: ações da liga, ou o torneio.
  void _openEventMenu(Map<String, dynamic> event) {
    final id = _eventId(event);
    if (id == null) return;
    if (isLadderLeagueEvent(event)) {
      _openEvent(event);
      return;
    }
    if (event['_kind'] == 'league') {
      showOrganizerLeagueActionsSheet(context, leagueId: id, league: event);
      return;
    }
    context.pushNamed(
      AppRouteNames.organizerTournamentDetail,
      pathParameters: {'tournamentId': id},
    );
  }

  /// "Adicionar etapa" só existe em liga publicada.
  VoidCallback? _addStageAction(Map<String, dynamic> event) {
    final id = _eventId(event);
    final isOpenLeague = event['_kind'] == 'league' &&
        !isLadderLeagueEvent(event) &&
        (event['listingStatus'] as String?) == 'open';
    if (!isOpenLeague || id == null) return null;
    return () => startLeagueStageWizard(context, ref, id);
  }

  VoidCallback? _discardDraftAction(Map<String, dynamic> event) {
    final id = _eventId(event);
    if (!isOrganizerEventDraft(event) || id == null) return null;
    return () => _confirmDiscardFirestoreEvent(
          kind: (event['_kind'] as String?) ?? 'tournament',
          eventId: id,
        );
  }

  List<Widget> _eventCards(
    List<Map<String, dynamic>> events,
    OrganizerHomeLayoutMode mode,
  ) {
    return [
      for (final event in events)
        if (mode != OrganizerHomeLayoutMode.compact)
          OrganizerEventTabletCard(
            dense: mode == OrganizerHomeLayoutMode.tabletPortrait,
            data: event,
            revenueLabel: _formatRevenue(_tournamentCollectedCents(event)),
            onOpen: () => _openEvent(event),
            onOpenMenu: () => _openEventMenu(event),
            onAddStage: _addStageAction(event),
            onDiscardDraft: _discardDraftAction(event),
          )
        else
          _OrganizerEventCard(
            data: event,
            revenueLabel: _formatRevenue(_tournamentCollectedCents(event)),
            onOpen: () => _openEvent(event),
            onOpenDetail: () => _openEventMenu(event),
            onAddStage: _addStageAction(event),
            onDiscardDraft: _discardDraftAction(event),
          ),
    ];
  }

  String _emptyEventsMessage({required bool searching}) {
    if (searching) return 'Nenhum evento encontrado para essa busca.';
    return _filter == OrganizerEventFilter.leagues
        ? 'Nenhuma liga ainda. Crie um circuito para começar.'
        : 'Nenhum evento ainda. Toque em criar evento para começar.';
  }

  int _totalEnrolled(List<Map<String, dynamic>> tournaments) {
    return tournaments.fold<int>(
      0,
      (sum, t) => sum + ((t['enrolledCount'] as num?)?.toInt() ?? 0),
    );
  }

  int _activeCount(List<Map<String, dynamic>> tournaments) {
    return tournaments.where((t) {
      final status = (t['listingStatus'] as String?) ?? '';
      return status == 'open' || status == 'draft';
    }).length;
  }

  String _formatRevenue(int cents) {
    if (cents <= 0) return 'R\$ 0';
    final value = cents / 100;
    if (value >= 1000) {
      return 'R\$ ${NumberFormat.compact(locale: 'pt_BR').format(value)}';
    }
    return formatBRL(value);
  }

  int _tournamentCollectedCents(Map<String, dynamic> event) {
    if (event['_kind'] != 'tournament') return 0;
    return (event['collectedCents'] as num?)?.toInt() ?? 0;
  }

  int _totalCollectedCents(List<Map<String, dynamic>> tournaments) {
    return tournaments.fold<int>(
      0,
      (sum, tournament) => sum + _tournamentCollectedCents(tournament),
    );
  }

  Future<void> _discardTournamentDraft({String? remoteDraftId}) async {
    try {
      await ref
          .read(tournamentCreateWizardProvider.notifier)
          .discardSession(remoteDraftId: remoteDraftId);
    } catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, 'Erro ao descartar rascunho: $e', isError: true);
    }
  }

  Future<void> _discardLeagueDraft({String? remoteDraftId}) async {
    try {
      await ref
          .read(leagueCreateWizardProvider.notifier)
          .discardSession(remoteDraftId: remoteDraftId);
    } catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, 'Erro ao descartar rascunho: $e', isError: true);
    }
  }

  Future<void> _discardStageDraft() async {
    try {
      await ref.read(leagueStageCreateWizardProvider.notifier).clearSession();
    } catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, 'Erro ao descartar rascunho: $e', isError: true);
    }
  }

  Future<void> _confirmDiscardFirestoreEvent({
    required String kind,
    required String eventId,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Descartar rascunho?'),
        content: const Text(
          'O rascunho será removido permanentemente do banco de dados.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Descartar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      if (kind == 'league') {
        await ref
            .read(leagueCreateWizardProvider.notifier)
            .discardSession(remoteDraftId: eventId);
      } else {
        await ref
            .read(tournamentCreateWizardProvider.notifier)
            .discardSession(remoteDraftId: eventId);
      }
    } catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, 'Erro ao descartar rascunho: $e', isError: true);
    }
  }

  /// Rascunhos guardados no aparelho (torneio, liga, etapa), em cima da lista.
  List<Widget> _localDraftBanners() {
    final banners = <Widget>[];
    if (ref.watch(hasMeaningfulLocalWizardSessionProvider)) {
      final draft = ref.watch(tournamentCreateDraftProvider);
      final step = ref.watch(tournamentCreateCurrentStepProvider);
      banners.add(
        _LocalDraftBanner(
          label: 'Torneio em andamento',
          name: draft.name.trim(),
          stepLabel: 'passo ${step.number}/${TournamentCreateStepX.total}',
          onContinue: () => context.pushNamed(routeNameForCreateStep(step)),
          onDiscard: () =>
              _discardTournamentDraft(remoteDraftId: draft.tournamentId),
        ),
      );
    }
    if (ref.watch(hasMeaningfulLocalLeagueWizardSessionProvider)) {
      final draft = ref.watch(leagueCreateDraftProvider);
      final step = ref.watch(leagueCreateCurrentStepProvider);
      banners.add(
        _LocalDraftBanner(
          label: 'Liga em andamento',
          name: draft.name.trim(),
          stepLabel: 'passo ${step.number}/${LeagueCreateStepX.total}',
          onContinue: () =>
              context.pushNamed(routeNameForLeagueCreateStep(step)),
          onDiscard: () => _discardLeagueDraft(remoteDraftId: draft.leagueId),
        ),
      );
    }
    final hasStageDraft =
        ref.watch(hasMeaningfulLocalStageWizardSessionProvider);
    final stageDraft = ref.watch(leagueStageCreateDraftProvider);
    if (hasStageDraft && stageDraft.leagueId.isNotEmpty) {
      final step = ref.watch(leagueStageCreateCurrentStepProvider);
      banners.add(
        _LocalDraftBanner(
          label: 'Etapa em andamento',
          name: stageDraft.stage.name.trim().isNotEmpty
              ? '${stageDraft.leagueName} · ${stageDraft.stage.name}'
              : stageDraft.leagueName,
          stepLabel: 'passo ${step.number}/${LeagueStageCreateStepX.total}',
          onContinue: () => context.pushNamed(
            routeNameForLeagueStageCreateStep(step),
            pathParameters: {'leagueId': stageDraft.leagueId},
          ),
          onDiscard: _discardStageDraft,
        ),
      );
    }
    return banners;
  }

  void _openPublicProfile() =>
      context.pushNamed(AppRouteNames.organizerPublicProfileEdit);

  void _openSettings() => showOrganizerSettingsSheet(context, ref);

  @override
  Widget build(BuildContext context) {
    final tournamentsAsync = ref.watch(managedOrganizerTournamentsProvider);
    final leaguesAsync = ref.watch(managedOrganizerLeaguesProvider);
    final banners = _localDraftBanners();

    return NexaShellScaffold(
      backgroundColor: context.themeColors.canvas,
      extendBody: true,
      body: ShellTabBarCollapseListener(
        controller: _tabBarCollapse,
        child: SafeArea(
          bottom: false,
          child: FadeSlideIn(
            child: tournamentsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => AppInlineErrorView(error: e),
              data: (tournaments) => leaguesAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => AppInlineErrorView(error: e),
                data: (leagues) {
                  final allEvents = _mergeEvents(tournaments, leagues);
                  // Tablet (com a barra lateral): painel com busca, cards em
                  // duas colunas e, deitado, "Torneios que eu opero" ao lado.
                  // No celular segue a coluna única.
                  return LayoutBuilder(
                    builder: (context, constraints) {
                      final mode = OrganizerHomeLayoutMode.resolve(
                        width: constraints.maxWidth,
                        hasRail: NexaNavRailScope.hasRailOf(context),
                      );
                      if (mode == OrganizerHomeLayoutMode.compact) {
                        return _buildCompact(allEvents, tournaments, banners);
                      }
                      return _buildTablet(
                          mode, allEvents, tournaments, banners);
                    },
                  );
                },
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: ListenableBuilder(
        listenable: _tabBarCollapse,
        builder: (context, _) => NexaBottomNavBar(
          collapseProgress: _tabBarCollapse.progress,
          isScrolling: _tabBarCollapse.isScrolling,
          currentIndex: _bottomNavIndex,
          onTap: (index) {
            if (index == 1) {
              showOrganizerSettingsSheet(context, ref);
              return;
            }
            setState(() => _bottomNavIndex = index);
          },
          centerAction: NexaBottomNavAction(
            label: 'Criar',
            icon: Icons.add_rounded,
            sfSymbol: 'plus',
            onPressed: _startCreate,
          ),
          items: const [
            NexaBottomNavItem(
              label: 'Eventos',
              icon: Icons.emoji_events_outlined,
              selectedIcon: Icons.emoji_events,
              sfSymbol: 'trophy',
              selectedSfSymbol: 'trophy.fill',
            ),
            NexaBottomNavItem(
              label: 'Ajustes',
              icon: Icons.settings_outlined,
              selectedIcon: Icons.settings_rounded,
              sfSymbol: 'gearshape',
              selectedSfSymbol: 'gearshape.fill',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTablet(
    OrganizerHomeLayoutMode mode,
    List<Map<String, dynamic>> allEvents,
    List<Map<String, dynamic>> tournaments,
    List<Widget> banners,
  ) {
    final query = _searchController.text;
    final filtered = filterOrganizerEvents(allEvents, _filter, query: query);
    return OrganizerHomeTabletLayout(
      sideColumn: mode == OrganizerHomeLayoutMode.tabletLandscape,
      banners: banners,
      activeCount: _activeCount(allEvents),
      closedCount: countClosedOrganizerEvents(allEvents),
      totalEnrolled: _totalEnrolled(tournaments),
      revenueLabel: _formatRevenue(_totalCollectedCents(tournaments)),
      filter: _filter,
      onFilterChanged: (value) => setState(() => _filter = value),
      searchController: _searchController,
      onSearchChanged: (_) => setState(() {}),
      cards: _eventCards(filtered, mode),
      emptyMessage: _emptyEventsMessage(searching: query.trim().isNotEmpty),
      onOpenPublicProfile: _openPublicProfile,
      onOpenSettings: _openSettings,
    );
  }

  Widget _buildCompact(
    List<Map<String, dynamic>> allEvents,
    List<Map<String, dynamic>> tournaments,
    List<Widget> banners,
  ) {
    final theme = Theme.of(context);
    // Folga inferior da lista = barra flutuante + inset da home indicator, para
    // o último card não ficar cortado atrás da bottom nav (que sobrepõe o
    // conteúdo via extendBody).
    final bottomNavClearance = nexaBottomNavBarHeight(context) +
        MediaQuery.viewPaddingOf(context).bottom +
        8;
    final filtered = filterOrganizerEvents(allEvents, _filter);

    return NexaReadableInset(
      builder: (context, inset) => ListView(
        padding: EdgeInsets.fromLTRB(
          20 + inset,
          12,
          20 + inset,
          bottomNavClearance,
        ),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'MODO ORGANIZADOR',
                      style: AppTypography.mono(
                        color: AppColors.brand,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Seus eventos',
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ],
                ),
              ),
              Material(
                color: context.themeColors.surfaceRaised,
                borderRadius: BorderRadius.circular(12),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: _openSettings,
                  child: const SizedBox(
                    width: 44,
                    height: 44,
                    child: Icon(Icons.settings_outlined, size: 22),
                  ),
                ),
              ),
            ],
          ),
          // if (canSwitch) ...[
          //   const SizedBox(height: 20),
          //   _RoleSwitchBanner(
          //     onTap: () => navigateToRoleSelection(context, ref),
          //   ),
          // ],
          const SizedBox(height: 20),
          _PublicProfileShortcut(onTap: _openPublicProfile),
          const SizedBox(height: 24),
          for (final banner in banners) ...[banner, const SizedBox(height: 20)],
          Row(
            children: [
              Expanded(
                child: _KpiCard(
                  icon: Icons.emoji_events_outlined,
                  value: '${_activeCount(allEvents)}',
                  label: 'Eventos ativos',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _KpiCard(
                  icon: Icons.person_add_alt_1_outlined,
                  value: '${_totalEnrolled(tournaments)}',
                  label: 'Inscritos no total',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _KpiCard(
                  icon: Icons.account_balance_wallet_outlined,
                  value: _formatRevenue(_totalCollectedCents(tournaments)),
                  label: 'Arrecadado',
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _FilterTabs(
            selected: _filter,
            onChanged: (value) => setState(() => _filter = value),
          ),
          const SizedBox(height: 20),
          if (filtered.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: context.themeColors.surfaceCard,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: context.themeColors.onSurfaceMuted
                      .withValues(alpha: 0.12),
                ),
              ),
              child: Text(
                _emptyEventsMessage(searching: false),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: context.themeColors.onSurfaceMuted,
                  height: 1.45,
                ),
              ),
            )
          else
            _OrganizerEventGrid(
              cards: _eventCards(filtered, OrganizerHomeLayoutMode.compact),
            ),
          const MyStaffTournamentsSection(horizontalPadding: 0),
        ],
      ),
    );
  }
}

class _RoleSwitchBanner extends StatelessWidget {
  const _RoleSwitchBanner({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.themeColors.surfaceCard,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: context.themeColors.onSurfaceMuted.withValues(alpha: 0.12),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.brand.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.swap_horiz_rounded,
                  color: AppColors.brand,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Trocar papel',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Entrar como atleta ou gestor de arena',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: context.themeColors.onSurfaceMuted,
                          ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: context.themeColors.onSurfaceMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LocalDraftBanner extends StatelessWidget {
  const _LocalDraftBanner({
    required this.label,
    required this.name,
    required this.stepLabel,
    required this.onContinue,
    required this.onDiscard,
  });

  final String label;
  final String name;
  final String stepLabel;
  final VoidCallback onContinue;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.brand.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.brand.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            style: AppTypography.mono(
              color: AppColors.brand,
              fontWeight: FontWeight.w800,
              fontSize: 10,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '$name · $stepLabel',
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: onContinue,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.brand,
                    foregroundColor: AppColors.black,
                  ),
                  child: const Text(
                    'Continuar',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              TextButton(onPressed: onDiscard, child: const Text('Descartar')),
            ],
          ),
        ],
      ),
    );
  }
}

/// Atalho para o editor da vitrine pública ("Perfil público") — o que os atletas veem.
class _PublicProfileShortcut extends StatelessWidget {
  const _PublicProfileShortcut({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Material(
      color: colors.surfaceCard,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: colors.onSurfaceMuted.withValues(alpha: 0.12),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.brand.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.storefront_outlined,
                  color: AppColors.brand,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Perfil público',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Logo, capa, bio e WhatsApp que os atletas veem',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceMuted,
                          ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: colors.onSurfaceMuted),
            ],
          ),
        ),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: context.themeColors.surfaceCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: context.themeColors.onSurfaceMuted.withValues(alpha: 0.12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: context.themeColors.onSurfaceMuted),
          const SizedBox(height: 10),
          Text(
            value,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: context.themeColors.onSurfaceMuted,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                ),
          ),
        ],
      ),
    );
  }
}

class _FilterTabs extends StatelessWidget {
  const _FilterTabs({required this.selected, required this.onChanged});

  final OrganizerEventFilter selected;
  final ValueChanged<OrganizerEventFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: context.themeColors.surfaceRaised,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          _FilterTab(
            label: 'Tudo',
            selected: selected == OrganizerEventFilter.all,
            onTap: () => onChanged(OrganizerEventFilter.all),
          ),
          _FilterTab(
            label: 'Ligas',
            selected: selected == OrganizerEventFilter.leagues,
            onTap: () => onChanged(OrganizerEventFilter.leagues),
          ),
          _FilterTab(
            label: 'Torneios',
            selected: selected == OrganizerEventFilter.tournaments,
            onTap: () => onChanged(OrganizerEventFilter.tournaments),
          ),
        ],
      ),
    );
  }
}

class _FilterTab extends StatelessWidget {
  const _FilterTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: selected ? AppColors.brand : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: selected
                        ? AppColors.black
                        : context.themeColors.onSurfaceMuted,
                  ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Lista de eventos do organizador. No celular é uma coluna; quando a
/// largura cabe dois cards da largura do celular (tablet), vira grade de 2
/// colunas, para a capa de altura fixa não ficar esticada e cortada.
class _OrganizerEventGrid extends StatelessWidget {
  const _OrganizerEventGrid({required this.cards});

  final List<Widget> cards;

  static const _gap = 14.0;

  /// Dois cards de ~300 de largura mais o espaço entre eles.
  static const _twoColumnMinWidth = 614.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < _twoColumnMinWidth) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final card in cards) ...[card, const SizedBox(height: _gap)],
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < cards.length; i += 2) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: cards[i]),
                  const SizedBox(width: _gap),
                  Expanded(
                    child: i + 1 < cards.length
                        ? cards[i + 1]
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
              const SizedBox(height: _gap),
            ],
          ],
        );
      },
    );
  }
}

class _OrganizerEventCard extends StatelessWidget {
  const _OrganizerEventCard({
    required this.data,
    required this.revenueLabel,
    required this.onOpen,
    required this.onOpenDetail,
    this.onAddStage,
    this.onDiscardDraft,
  });

  final Map<String, dynamic> data;
  final String revenueLabel;
  final VoidCallback onOpen;
  final VoidCallback onOpenDetail;
  final VoidCallback? onAddStage;
  final VoidCallback? onDiscardDraft;

  static const _heroHeight = 132.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = (data['name'] as String?) ?? 'Evento';
    final locationName = (data['locationName'] as String?) ??
        (data['location'] as String?) ??
        '';
    final status = organizerEventListingStatus(data);
    final isDraft = isOrganizerEventDraft(data);
    final enrolled = (data['enrolledCount'] as num?)?.toInt() ?? 0;
    final capacity = _capacity(data);
    final isLeagueDoc = data['_kind'] == 'league';
    final isLeague = isLeagueDoc || data['leagueId'] != null;
    final dateLabel = (data['dateLabel'] as String?) ??
        (data['seasonLabel'] as String?) ??
        '';
    final plannedStages = isLeagueDoc
        ? ((data['plannedStagesCount'] as num?)?.toInt() ??
            ((data['stages'] is List) ? (data['stages'] as List).length : null))
        : (data['leagueStageOrder'] as num?)?.toInt();
    final imageUrl = organizerEventImageUrl(data);
    final isLive =
        status == 'open' && organizerEventIsSoon(data, now: DateTime.now());
    final fillRatio = capacity > 0 ? enrolled / capacity : 0.0;

    return Container(
      decoration: BoxDecoration(
        color: context.themeColors.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: context.themeColors.onSurfaceMuted.withValues(alpha: 0.12),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: _heroHeight,
            child: Stack(
              fit: StackFit.expand,
              children: [
                OrganizerEventCover(imageUrl: imageUrl, isLeague: isLeague),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 64,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          AppColors.black.withValues(alpha: 0.72),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 12,
                  left: 12,
                  child: OrganizerEventHeroBadge(
                    label: isLeague ? 'LIGA' : 'TORNEIO',
                  ),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: OrganizerEventStatusBadge(
                    isLive: isLive,
                    status: status,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  name,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  organizerEventSubtitle(
                    isLeague: isLeague,
                    locationName: isLeagueDoc
                        ? ((data['city'] as String?) ?? '')
                        : locationName,
                    dateLabel: dateLabel,
                    stageOrder: plannedStages,
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: context.themeColors.onSurfaceMuted,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 14),
                Divider(
                  height: 1,
                  color: context.themeColors.onSurfaceMuted.withValues(
                    alpha: 0.12,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    // _Metric(
                    //   label: capacity > 0 ? '$enrolled/$capacity' : '$enrolled',
                    //   caption: 'Inscritos',
                    // // ),
                    // const Spacer(),
                    _Metric(
                      label: revenueLabel,
                      caption: 'Arrecadado',
                      valueColor: context.themeColors.win,
                    ),
                  ],
                ),
                // if (capacity > 0 && !isDraft) ...[
                //   const SizedBox(height: 12),
                //   ClipRRect(
                //     borderRadius: BorderRadius.circular(4),
                //     child: LinearProgressIndicator(
                //       value: fillRatio.clamp(0.0, 1.0),
                //       minHeight: 6,
                //       backgroundColor: context.themeColors.onSurfaceMuted
                //           .withValues(alpha: 0.15),
                //       color: AppColors.brand,
                //     ),
                //   ),
                // ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: isDraft
                          ? FilledButton(
                              onPressed: onOpen,
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.brand,
                                foregroundColor: AppColors.black,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: const Text(
                                'Continuar rascunho',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            )
                          : OutlinedButton(
                              onPressed: onOpen,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: context.themeColors.onSurface,
                                side: BorderSide(
                                  color: context.themeColors.onSurfaceMuted
                                      .withValues(alpha: 0.25),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: Text(
                                isLeagueDoc
                                    ? 'Ver circuito'
                                    : 'Gerenciar inscrições',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                    ),
                    const SizedBox(width: 10),
                    Material(
                      color: context.themeColors.surfaceRaised,
                      borderRadius: BorderRadius.circular(12),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: onOpenDetail,
                        child: const SizedBox(
                          width: 48,
                          height: 48,
                          child: Icon(Icons.more_horiz_rounded),
                        ),
                      ),
                    ),
                  ],
                ),
                if (isDraft && onDiscardDraft != null) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton(
                      onPressed: onDiscardDraft,
                      child: const Text('Descartar rascunho'),
                    ),
                  ),
                ],
                if (onAddStage != null) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton.icon(
                      onPressed: onAddStage,
                      icon: const Icon(Icons.add_circle_outline, size: 18),
                      label: const Text(
                        'Adicionar etapa',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  int _capacity(Map<String, dynamic> data) {
    final capacity = (data['capacity'] as num?)?.toInt();
    if (capacity != null && capacity > 0) return capacity;

    final categories = data['categories'];
    if (categories is List && categories.isNotEmpty) {
      return categories.fold<int>(0, (sum, item) {
        if (item is! Map) return sum;
        final spots = (item['maxTeams'] as num?)?.toInt() ??
            (item['spotsTotal'] as num?)?.toInt() ??
            0;
        return sum + spots;
      });
    }
    return 0;
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.caption, this.valueColor});

  final String label;
  final String caption;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: valueColor,
              ),
        ),
        Text(
          caption,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: context.themeColors.onSurfaceMuted,
                fontWeight: FontWeight.w600,
              ),
        ),
      ],
    );
  }
}
