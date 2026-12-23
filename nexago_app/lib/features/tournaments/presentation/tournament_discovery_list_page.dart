import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/friendly_error_message.dart';
import '../../../core/layout/nexa_content_width.dart';
import '../../../core/router/routes.dart';
import '../../../core/search/search_keywords.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/system_ui_overlay_style.dart';
import '../../../core/ui/app_status_views.dart';
import '../../../core/ui/nexa_async_view.dart';
import '../../../core/ui/rebuild_at.dart';
import '../data/my_tournament_registrations_repository.dart';
import '../domain/discovery_spotlight_logic.dart';
import '../domain/discovery_spotlight_models.dart';
import '../domain/tournament_discovery_helpers.dart';
import '../domain/tournament_discovery_models.dart';
import '../domain/tournament_discovery_providers.dart';
import 'widgets/discovery_spotlight/spotlight_empty_state.dart';
import 'widgets/discovery_spotlight/spotlight_filters_sheet.dart';
import 'widgets/discovery_spotlight/spotlight_leagues_notice.dart';
import 'widgets/discovery_spotlight/spotlight_list_view.dart';
import 'widgets/discovery_spotlight/spotlight_mode_toggle_button.dart';
import 'widgets/discovery_spotlight/spotlight_segment_switcher.dart';
import 'widgets/discovery_spotlight/spotlight_skeleton.dart';
import 'widgets/discovery_spotlight/spotlight_stage_view.dart';
import 'widgets/discovery_spotlight/spotlight_top_bar.dart';

void _handleDiscoveryListBack(BuildContext context) {
  if (context.canPop()) {
    context.pop();
    return;
  }
  context.go('${AppRoutes.discover}?tab=competir');
}

/// Torneios e ligas: um pôster por vez (palco) ou a mesma seleção em lista,
/// com recorte, busca e filtros na barra superior.
class TournamentDiscoveryListPage extends ConsumerStatefulWidget {
  const TournamentDiscoveryListPage({
    super.key,
    this.initialSearchOpen = false,
    this.initialQuery = '',
  });

  final bool initialSearchOpen;
  final String initialQuery;

  @override
  ConsumerState<TournamentDiscoveryListPage> createState() =>
      _TournamentDiscoveryListPageState();
}

class _TournamentDiscoveryListPageState
    extends ConsumerState<TournamentDiscoveryListPage> {
  static const _searchDelay = Duration(milliseconds: 350);

  /// Rolagem a partir da qual a barra superior ganha fundo.
  static const double _solidBarOffset = 84;
  static const double _toggleMargin = AppSpacing.xxl;

  DiscoveryViewMode _mode = DiscoveryViewMode.posters;
  DiscoveryListSegment _segment = DiscoveryListSegment.all;
  DiscoveryFilters _filters = DiscoveryFilters.empty;
  int _index = 0;

  /// Pôster em que o atleta parou. Os dados são ao vivo: se o baralho mudar de
  /// ordem, ele continua no mesmo evento. Nulo = primeiro do baralho.
  String? _currentItemId;

  // Com texto inicial a busca já abre: senão a tela ficaria filtrada sem
  // nada mostrando o porquê.
  late bool _searching =
      widget.initialSearchOpen || widget.initialQuery.trim().isNotEmpty;
  late String _query = widget.initialQuery.trim();
  late final TextEditingController _searchController = TextEditingController(
    text: widget.initialQuery,
  );
  final FocusNode _searchFocus = FocusNode();
  Timer? _searchDebounce;

  final ScrollController _listController = ScrollController();
  bool _listScrolled = false;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    _listController.addListener(_onListScroll);
    if (widget.initialSearchOpen) _focusSearch();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _searchFocus.dispose();
    _listController.dispose();
    super.dispose();
  }

  // ── Estado ──────────────────────────────────────────────────────────────

  void _focusSearch() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  /// Todo recorte novo recomeça do primeiro pôster e do topo da lista.
  ///
  /// Com [replacesList] a lista que entra é outra e já nasce no topo: mexer
  /// na rolagem faria a que está saindo pular antes de sumir.
  void _applySelection(VoidCallback change, {bool replacesList = false}) {
    setState(() {
      change();
      _index = 0;
      _currentItemId = null;
      _listScrolled = false;
    });
    if (replacesList || !_listController.hasClients) return;
    _listController.jumpTo(0);
  }

  void _onSearchChanged() {
    _searchDebounce?.cancel();
    // O controller também avisa quando só o cursor anda.
    if (_searchController.text.trim() == _query) return;
    _searchDebounce = Timer(_searchDelay, _commitSearch);
  }

  void _commitSearch() {
    _searchDebounce?.cancel();
    final text = _searchController.text.trim();
    if (!mounted || text == _query) return;
    _applySelection(() => _query = text);
  }

  void _openSearch() {
    setState(() => _searching = true);
    _focusSearch();
  }

  void _closeSearch() {
    _searchFocus.unfocus();
    _searchController.clear();
    _commitSearch();
    setState(() => _searching = false);
  }

  /// Tocar de novo na sugestão ativa desfaz a busca.
  void _onSuggestionTap(String suggestion) {
    final next = _searchController.text.trim() == suggestion ? '' : suggestion;
    _searchController.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    _searchFocus.unfocus();
    _commitSearch();
  }

  void _clearAll() {
    _closeSearch();
    _applySelection(() => _filters = DiscoveryFilters.empty);
  }

  void _setMode(DiscoveryViewMode mode) {
    _searchFocus.unfocus();
    setState(() {
      _mode = mode;
      _listScrolled = false;
    });
  }

  void _onListScroll() {
    // Durante a troca de modo a lista que sai e a que entra podem coexistir.
    if (_listController.positions.length != 1) return;
    final scrolled = _listController.offset > _solidBarOffset;
    if (scrolled != _listScrolled) setState(() => _listScrolled = scrolled);
  }

  // ── Dados ───────────────────────────────────────────────────────────────

  void _reloadCatalog() {
    ref.invalidate(discoveryTournamentsProvider);
    ref.invalidate(discoveryLeaguesProvider);
  }

  void _reloadLeagues() => ref.invalidate(discoveryLeaguesProvider);

  Future<void> _refresh() async {
    _reloadCatalog();
    ref.invalidate(myTournamentRegistrationsProvider);
    if (isSearchTermLongEnough(_query)) {
      ref.invalidate(discoveryTournamentKeywordSearchProvider(_query));
      ref.invalidate(discoveryLeagueKeywordSearchProvider(_query));
    }
  }

  /// Resultado do servidor quando ele trouxe algo; senão, a lista inteira com
  /// a busca local por texto.
  _SearchPools _watchPools({
    required List<DiscoveryTournament> tournaments,
    required List<DiscoveryLeague> leagues,
    required List<String> suggestions,
  }) {
    // Sugestão sai dos dados já carregados: o servidor só acharia quem tem o
    // esporte ou a arena nas palavras-chave e esconderia o resto.
    if (!isSearchTermLongEnough(_query) || suggestions.contains(_query)) {
      return _SearchPools(
        tournaments: tournaments,
        leagues: leagues,
        tournamentQuery: _query,
        leagueQuery: _query,
      );
    }
    final tournamentHits = ref.watch(
      discoveryTournamentKeywordSearchProvider(_query),
    );
    final leagueHits = ref.watch(discoveryLeagueKeywordSearchProvider(_query));
    final foundTournaments = _hitsOrNull(tournamentHits);
    final foundLeagues = _hitsOrNull(leagueHits);
    return _SearchPools(
      tournaments: foundTournaments ?? tournaments,
      leagues: foundLeagues ?? leagues,
      tournamentQuery: foundTournaments == null ? _query : '',
      leagueQuery: foundLeagues == null ? _query : '',
      loading: (tournamentHits.isLoading && !tournamentHits.hasValue) ||
          (leagueHits.isLoading && !leagueHits.hasValue),
    );
  }

  static List<T>? _hitsOrNull<T>(AsyncValue<List<T>> result) {
    if (result.hasError) return null;
    final hits = result.valueOrNull;
    return hits == null || hits.isEmpty ? null : hits;
  }

  /// Próxima abertura de inscrição: quem está parado na tela vê o botão
  /// liberar na hora marcada, sem precisar rolar nem atualizar.
  static DateTime? _nextOpening(List<DiscoveryTournament> tournaments) {
    final now = DateTime.now();
    DateTime? next;
    for (final tournament in tournaments) {
      final opensAt = tournament.registrationOpensAt;
      if (opensAt == null || !opensAt.isAfter(now)) continue;
      if (next == null || opensAt.isBefore(next)) next = opensAt;
    }
    return next;
  }

  /// O [RebuildAt] agenda um instante só e, ao disparar, refaz apenas o corpo:
  /// refazer a página escolhe a abertura seguinte.
  void _scheduleFollowingOpening() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  // ── Navegação ───────────────────────────────────────────────────────────

  void _open({
    required SpotlightItemKind kind,
    DiscoveryTournament? tournament,
    DiscoveryLeague? league,
  }) {
    _searchFocus.unfocus();
    if (kind == SpotlightItemKind.league && league != null) {
      context.pushNamed(
        AppRouteNames.leagueDetail,
        pathParameters: {'leagueId': league.id},
      );
      return;
    }
    if (tournament == null) return;
    context.pushNamed(
      AppRouteNames.tournamentDetail,
      pathParameters: {'tournamentId': tournament.id},
    );
  }

  Future<void> _openFilters({
    required _SpotlightQuery query,
    required List<DiscoveryTournament> tournaments,
    required List<DiscoveryLeague> leagues,
  }) async {
    _searchFocus.unfocus();
    final applied = await showSpotlightFiltersSheet(
      context,
      initial: _filters,
      sportOptions: discoverySportOptions(
        tournaments: tournaments,
        leagues: leagues,
      ),
      dateShortcuts: discoveryDateShortcuts(query.now),
      priceStops: discoveryPriceStops(tournaments),
      countFor: (draft) => query.run(draft).resultCount,
    );
    if (!mounted || applied == null || applied == _filters) return;
    _applySelection(() => _filters = applied);
  }

  // ── Tela ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final tournaments = ref.watch(discoveryTournamentsProvider).valueOrNull;
    final opening = _nextOpening(tournaments ?? const []);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // No escuro os ícones ficam claros; no claro o palco é claro também.
      value: systemUiOverlayForBrightness(Theme.of(context).brightness),
      child: Scaffold(
        backgroundColor: context.themeColors.canvas,
        // O teclado cobre o painel em vez de espremer o pôster.
        resizeToAvoidBottomInset: false,
        body: RebuildAt(
          instant: opening,
          builder: (context, now) {
            if (opening != null && !now.isBefore(opening)) {
              _scheduleFollowingOpening();
            }
            return _buildBody(context, now);
          },
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, DateTime now) {
    final tournamentsAsync = ref.watch(discoveryTournamentsProvider);
    final leaguesAsync = ref.watch(discoveryLeaguesProvider);
    final registrations =
        ref.watch(myTournamentRegistrationsProvider).valueOrNull ?? const [];
    final tournaments = tournamentsAsync.valueOrNull;
    final leagues = leaguesAsync.valueOrNull ?? const <DiscoveryLeague>[];

    final suggestions = _searching && tournaments != null
        ? discoverySearchSuggestions(tournaments: tournaments, leagues: leagues)
        : const <String>[];
    final pools = _watchPools(
      tournaments: tournaments ?? const [],
      leagues: leagues,
      suggestions: suggestions,
    );
    final query = _SpotlightQuery(
      pools: pools,
      allTournaments: tournaments ?? const [],
      allLeagues: leagues,
      registrations: registrations,
      segment: _segment,
      now: now,
    );
    final barInset =
        MediaQuery.paddingOf(context).top + SpotlightTopBar.contentHeight;
    final stateInset = suggestions.isEmpty
        ? barInset
        : barInset + SpotlightTopBar.suggestionsHeight;
    final error = tournamentsAsync.error;

    return Stack(
      fit: StackFit.expand,
      children: [
        NexaAsyncView<List<DiscoveryTournament>>(
          value: tournamentsAsync,
          skeleton: SpotlightSkeleton(topInset: barInset),
          errorMessage: error == null
              ? ''
              : friendlyErrorMessage(
                  error,
                  action: 'Não foi possível carregar os torneios',
                ),
          onRetry: _reloadCatalog,
          data: (_) => _buildContent(
            spotlight: query.run(_filters),
            leaguesAsync: leaguesAsync,
            searchLoading: pools.loading,
            barInset: barInset,
            stateInset: stateInset,
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SpotlightTopBar(
            segment: _segment,
            onSegmentChanged: (segment) {
              if (segment == _segment) return;
              _applySelection(() => _segment = segment, replacesList: true);
            },
            onBack: () => _handleDiscoveryListBack(context),
            searching: _searching,
            searchController: _searchController,
            searchFocus: _searchFocus,
            onOpenSearch: _openSearch,
            onCloseSearch: _closeSearch,
            suggestions: suggestions,
            onSuggestionTap: _onSuggestionTap,
            activeFilterCount: _filters.activeCount,
            onOpenFilters: tournaments == null
                ? null
                : () => _openFilters(
                      query: query,
                      tournaments: tournaments,
                      leagues: leagues,
                    ),
            solid: _mode == DiscoveryViewMode.list &&
                (_listScrolled || _searching),
            onPhoto: context.themeColors.isDark,
          ),
        ),
      ],
    );
  }

  Widget _buildContent({
    required DiscoverySpotlight spotlight,
    required AsyncValue<List<DiscoveryLeague>> leaguesAsync,
    required bool searchLoading,
    required double barInset,
    required double stateInset,
  }) {
    final leaguesError = leaguesAsync.hasValue ? null : leaguesAsync.error;
    final Widget child;
    if (spotlight.isEmpty) {
      child = _buildWithoutResults(
        leaguesError: leaguesError,
        loading: searchLoading || leaguesAsync.isLoading,
        topInset: stateInset,
      );
    } else if (_mode == DiscoveryViewMode.posters) {
      child = _buildStage(spotlight, stateInset, leaguesError);
    } else {
      child = _buildList(spotlight, barInset, leaguesError);
    }
    return SpotlightSegmentSwitcher(
      segment: _segment,
      child: AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : AppMotion.base,
        layoutBuilder: (current, previous) => Stack(
          fit: StackFit.expand,
          children: [...previous, if (current != null) current],
        ),
        child: child,
      ),
    );
  }

  Widget _buildWithoutResults({
    required Object? leaguesError,
    required bool loading,
    required double topInset,
  }) {
    if (loading) {
      return SpotlightSkeleton(
        key: const ValueKey('loading'),
        topInset: topInset,
      );
    }
    // "Nenhuma liga" seria mentira: elas não carregaram.
    if (leaguesError != null && _segment == DiscoveryListSegment.leagues) {
      return SpotlightCenteredState(
        key: const ValueKey('leagues-error'),
        topInset: topInset,
        child: AppErrorView(
          title: 'Algo deu errado',
          message: friendlyErrorMessage(
            leaguesError,
            action: 'Não foi possível carregar as ligas',
          ),
          onRetry: _reloadLeagues,
        ),
      );
    }
    final canClear = _filters.isActive || _query.isNotEmpty;
    return SpotlightEmptyState(
      key: const ValueKey('empty'),
      segment: _segment,
      topInset: topInset,
      onClear: canClear ? _clearAll : null,
    );
  }

  Widget _buildStage(
    DiscoverySpotlight spotlight,
    double topInset,
    Object? leaguesError,
  ) {
    final showNotice =
        leaguesError != null && _segment != DiscoveryListSegment.tournaments;
    final deck = spotlight.deck;
    final kept = _currentItemId == null
        ? 0
        : deck.indexWhere((item) => item.id == _currentItemId);
    final index = kept >= 0 ? kept : _index.clamp(0, deck.length - 1);
    return SpotlightStageView(
      key: const ValueKey('stage'),
      items: deck,
      index: index,
      onIndexChanged: (next) => setState(() {
        _index = next;
        _currentItemId = next < deck.length ? deck[next].id : null;
      }),
      onOpenItem: (item) => _open(
        kind: item.kind,
        tournament: item.tournament,
        league: item.league,
      ),
      onToggleMode: () => _setMode(DiscoveryViewMode.list),
      topInset: topInset,
      notice:
          showNotice ? SpotlightLeaguesNotice(onRetry: _reloadLeagues) : null,
    );
  }

  Widget _buildList(
    DiscoverySpotlight spotlight,
    double topInset,
    Object? leaguesError,
  ) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    // O teclado cobre a tela em vez de encolhê-la: o fim da lista precisa
    // subir por cima dele.
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final hero = spotlight.deck.first;
    return Stack(
      key: const ValueKey('list'),
      fit: StackFit.expand,
      children: [
        SpotlightListView(
          controller: _listController,
          sections: spotlight.sections,
          summaryLabel: spotlight.summaryLabel,
          onOpenRow: (row) => _open(
            kind: row.kind,
            tournament: row.tournament,
            league: row.league,
          ),
          onOpenMine: (card) => _open(
            kind: card.kind,
            tournament: card.tournament,
            league: card.league,
          ),
          onRefresh: _refresh,
          topInset: topInset,
          bottomInset: keyboard +
              safeBottom +
              _toggleMargin +
              SpotlightModeToggleButton.size,
          heroCoverUrl: hero.coverUrl,
          heroSport: hero.sport,
          leaguesError: _segment == DiscoveryListSegment.tournaments
              ? null
              : leaguesError,
        ),
        NexaReadableInset(
          builder: (context, inset) => Align(
            alignment: Alignment.bottomRight,
            child: Padding(
              padding: EdgeInsets.only(
                right: inset + AppSpacing.screenH,
                bottom: safeBottom + _toggleMargin,
              ),
              child: SpotlightModeToggleButton(
                mode: DiscoveryViewMode.list,
                onTap: () => _setMode(DiscoveryViewMode.posters),
                onPhoto: context.themeColors.isDark,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// De onde saem torneios e ligas para a busca atual.
class _SearchPools {
  const _SearchPools({
    required this.tournaments,
    required this.leagues,
    required this.tournamentQuery,
    required this.leagueQuery,
    this.loading = false,
  });

  final List<DiscoveryTournament> tournaments;
  final List<DiscoveryLeague> leagues;
  final String tournamentQuery;
  final String leagueQuery;
  final bool loading;
}

/// Tudo que define o resultado, menos os filtros: a folha roda o mesmo
/// recorte com o rascunho dela para contar.
class _SpotlightQuery {
  const _SpotlightQuery({
    required this.pools,
    required this.allTournaments,
    required this.allLeagues,
    required this.registrations,
    required this.segment,
    required this.now,
  });

  final _SearchPools pools;

  /// Sem o corte da busca: a régua das ligas e o resumo contam por aqui.
  final List<DiscoveryTournament> allTournaments;
  final List<DiscoveryLeague> allLeagues;
  final List<MyTournamentRegistration> registrations;
  final DiscoveryListSegment segment;
  final DateTime now;

  DiscoverySpotlight run(DiscoveryFilters filters) {
    return buildDiscoverySpotlight(
      DiscoverySpotlightInput(
        tournaments: pools.tournaments,
        leagues: pools.leagues,
        allTournaments: allTournaments,
        allLeagues: allLeagues,
        registrations: registrations,
        segment: segment,
        filters: filters,
        now: now,
        tournamentQuery: pools.tournamentQuery,
        leagueQuery: pools.leagueQuery,
      ),
    );
  }
}

bool leagueHasRegistration({
  required DiscoveryLeague league,
  required List<MyTournamentRegistration> regs,
}) {
  final ids = regs.map((r) => r.tournamentId).toSet();
  for (final stage in league.stages) {
    for (final tid in stage.tournamentIds) {
      if (ids.contains(tid)) return true;
    }
  }
  return false;
}

bool leagueHasOpenTournaments({
  required DiscoveryLeague league,
  required List<DiscoveryTournament> tournaments,
}) {
  if (league.isLadder) return isLadderLeagueOpen(league);
  final inLeague = <String>{};
  for (final stage in league.stages) {
    inLeague.addAll(stage.tournamentIds);
  }
  for (final t in tournaments) {
    if (!inLeague.contains(t.id)) continue;
    if (t.status == TournamentListingStatus.open) return true;
  }
  return false;
}
