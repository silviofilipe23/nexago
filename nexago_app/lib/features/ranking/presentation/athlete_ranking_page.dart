import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/nexa_content_width.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/ui/app_status_views.dart';
import '../../tournaments/domain/team_profile/team_share_card.dart';
import '../../tournaments/presentation/team_profile/share/team_share_card_loader_page.dart';
import '../domain/ranking_field.dart';
import '../domain/ranking_list_mapper.dart';
import '../domain/ranking_list_models.dart';
import '../domain/ranking_logic.dart';
import '../domain/ranking_movement.dart';
import '../domain/ranking_providers.dart';
import '../domain/ranking_story.dart';
import 'ranking_story_page.dart';
import 'widgets/ranking_dock.dart';
import 'widgets/ranking_filters_sheet.dart';
import 'widgets/ranking_nav_row.dart';
import 'widgets/ranking_row.dart';
import 'widgets/ranking_share_sheet.dart';
import 'widgets/ranking_sheet_header.dart';
import 'widgets/ranking_stage.dart';
import 'widgets/ranking_stage_sliver.dart';

/// Ranking em palco: os três primeiros num pódio fixo atrás de uma folha que
/// sobe por cima dele e encaixa sob a barra flutuante, com a classificação a
/// partir do 4º. A posição de quem está vendo mora na doca de vidro embaixo.
class AthleteRankingPage extends ConsumerStatefulWidget {
  const AthleteRankingPage({super.key, this.storyRequest});

  /// Abre o editor do story da posição assim que a lista do pedido carregar
  /// (push do dia seguinte ao torneio). Fora do recorte, fica só o ranking.
  final RankingStoryRequest? storyRequest;

  @override
  ConsumerState<AthleteRankingPage> createState() => _AthleteRankingPageState();
}

class _AthleteRankingPageState extends ConsumerState<AthleteRankingPage>
    with SingleTickerProviderStateMixin {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  final _sheetHeaderKey = GlobalKey();
  var _searchOpen = false;
  var _searchQuery = '';

  /// 1 = palco montado; 0 = folha encaixada no topo. A busca fecha o palco:
  /// ela lista todo mundo, do 1º em diante.
  late final AnimationController _stageOpen = AnimationController(
    vsync: this,
    duration: AppMotion.base,
    value: 1,
  );

  /// Pedido do story ainda por atender: some ao abrir o editor ou ao ver que
  /// o atleta não está na lista pedida.
  RankingStoryRequest? _storyRequest;

  /// Vão entre a barra flutuante e a folha encaixada.
  static const _sheetGap = 9.0;

  /// Linhas do esqueleto: bastantes para a folha continuar encaixada enquanto
  /// outro recorte carrega.
  static const _skeletonRows = 12;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      setState(() => _searchQuery = _searchController.text);
    });
    _takeStoryRequest(widget.storyRequest);
  }

  @override
  void didUpdateWidget(AthleteRankingPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Push tocado com o ranking já aberto: o router reaproveita a tela.
    if (widget.storyRequest != oldWidget.storyRequest) {
      _takeStoryRequest(widget.storyRequest);
    }
  }

  /// Põe a tela no recorte do pedido. O Riverpod não aceita escrita no meio do
  /// ciclo de vida do widget: entra depois do frame.
  void _takeStoryRequest(RankingStoryRequest? request) {
    _storyRequest = request;
    if (request == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final notifier = ref.read(rankingPageFilterProvider.notifier);
      notifier.state = request.filterFrom(notifier.state);
    });
  }

  /// Abre o editor uma vez, quando a lista na tela já é a do pedido.
  void _serveStoryRequest({
    required AsyncValue<List<RankingListEntry>> entriesAsync,
    required List<RankingListEntry> entries,
    required RankingListEntry? myEntry,
    required RankingPageFilter filter,
    required String sportCode,
  }) {
    final request = _storyRequest;
    if (request == null ||
        entriesAsync.isLoading ||
        !request.isServedBy(filter, sportCode)) {
      return;
    }
    _storyRequest = null;
    if (myEntry == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _shareMyPosition(
        entry: myEntry,
        entries: entries,
        filter: filter,
        sportCode: sportCode,
      );
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    _stageOpen.dispose();
    super.dispose();
  }

  /// Rolagem em que a folha está encaixada sob a barra.
  double get _dockOffset => RankingStage.travel * _stageOpen.value;

  void _toggleSearch() {
    final opening = !_searchOpen;
    final offset = _scrollController.hasClients ? _scrollController.offset : 0;
    setState(() {
      _searchOpen = opening;
      if (!opening) {
        _searchController.clear();
        _searchQuery = '';
      }
    });
    // A folha sai de onde está: o que já rolou sobre o palco vira abertura.
    if (opening) {
      _stageOpen.value =
          (1 - offset / RankingStage.travel).clamp(0, 1).toDouble();
    }
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    final target = opening ? 0.0 : 1.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _stageOpen.value = target;
    } else {
      _stageOpen.animateTo(target, curve: AppMotion.curve);
    }
  }

  /// Outro recorte é outra lista: volta para o começo dela, sem desencaixar a
  /// folha.
  void _rewindList() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.offset > _dockOffset) {
      _scrollController.jumpTo(_dockOffset);
    }
  }

  /// Leva até a linha do atleta, no meio do espaço entre o topo da folha e a
  /// doca. Quem está no pódio volta para o palco.
  void _scrollToEntry(
    RankingListEntry entry,
    List<RankingListEntry> rows, {
    required double rowHeight,
  }) {
    HapticFeedback.selectionClick();
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    final index = rows.indexWhere((e) => e.rank == entry.rank);
    var target = 0.0;
    if (index >= 0) {
      final header = _sheetHeaderKey.currentContext?.size?.height ?? 0;
      final visible = position.viewportDimension -
          header -
          RankingDock.extentOf(context);
      target = _dockOffset + (index + 0.5) * rowHeight - visible / 2;
    }
    target = target.clamp(position.minScrollExtent, position.maxScrollExtent);
    if (MediaQuery.disableAnimationsOf(context)) {
      _scrollController.jumpTo(target);
    } else {
      _scrollController.animateTo(
        target,
        duration: AppMotion.slow,
        curve: AppMotion.curve,
      );
    }
  }

  Future<void> _refresh() async {
    invalidateRankingListCache(ref);
    try {
      await ref.read(rankingListEntriesProvider.future);
    } catch (_) {
      // A falha já aparece na folha, com "Tentar novamente".
    }
  }

  void _openProfile(RankingListEntry entry, RankingListMode mode) {
    final id = entry.entityId.trim();
    if (id.isEmpty) return;
    if (mode == RankingListMode.athletes) {
      context.pushNamed(
        AppRouteNames.athleteProfile,
        queryParameters: {'userId': id},
      );
      return;
    }
    context.pushNamed(
      AppRouteNames.teamProfile,
      pathParameters: {'teamId': id},
    );
  }

  /// A posição vem da lista inteira do recorte, não da busca: a busca não
  /// renumera, e o "entre N" conta todo mundo. Duplas e equipes abrem o card
  /// da equipe no estilo Ranking; o atleta, o story do ranking.
  void _shareMyPosition({
    required RankingListEntry entry,
    required List<RankingListEntry> entries,
    required RankingPageFilter filter,
    required String sportCode,
  }) {
    final story = rankingStoryDataFrom(
      entry: entry,
      entries: entries,
      filter: filter,
      sportLabel: rankingSportLabel(sportCode),
    );
    if (story.isTeam && entry.entityId.trim().isNotEmpty) {
      openTeamShareCardFor(
        context,
        teamId: entry.entityId.trim(),
        style: TeamShareCardStyle.ranking,
        adapt: (card) => teamShareCardForRanking(card, story),
      );
      return;
    }
    openRankingStory(context, story);
  }

  VoidCallback? _profileTap(RankingListEntry entry, RankingListMode mode) {
    final id = entry.entityId.trim();
    if (id.isEmpty) return null;
    return () => _openProfile(entry, mode);
  }

  void _setFilter(RankingPageFilter next) =>
      ref.read(rankingPageFilterProvider.notifier).state = next;

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(rankingPageFilterProvider);
    ref.listen(rankingPageFilterProvider, (_, __) => _rewindList());
    final entriesAsync = ref.watch(rankingListEntriesProvider);
    final sportCode =
        ref.watch(rankingSportProvider).valueOrNull ?? kDefaultRankingSport;
    final sportLabel = rankingSportLabel(sportCode);

    // `null` enquanto carrega ou com erro.
    final entries = entriesAsync.when<List<RankingListEntry>?>(
      loading: () => null,
      error: (_, __) => null,
      data: (entries) => entries,
    );
    // Quem tem mais de uma dupla no recorte compartilha a melhor.
    final myEntry = entries == null
        ? null
        : sortedRankingEntries(entries)
            .where((e) => e.isCurrentUser)
            .firstOrNull;
    if (entries != null) {
      _serveStoryRequest(
        entriesAsync: entriesAsync,
        entries: entries,
        myEntry: myEntry,
        filter: filter,
        sportCode: sportCode,
      );
    }

    final navTop = math.max(MediaQuery.paddingOf(context).top, AppSpacing.sm);
    final rowHeight = RankingRow.heightOf(context);
    final rows = entries == null
        ? const <RankingListEntry>[]
        : _searchOpen
            ? sortedRankingEntries(
                filterRankingEntriesBySearch(entries, _searchQuery),
              )
            : listEntriesFromRank4(entries);
    // Na busca a lista não é a do recorte: a posição sai de cena.
    final dockEntry = _searchOpen ? null : myEntry;
    final bottomPadding = dockEntry != null
        ? RankingDock.extentOf(context) + AppSpacing.xxl
        : MediaQuery.paddingOf(context).bottom + AppSpacing.sectionGap;

    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      body: NexaReadableInset(
        builder: (context, inset) {
          final side = AppSpacing.screenH + inset;
          return Stack(
            children: [
              const Positioned.fill(child: RankingStageGlow()),
              Positioned.fill(
                top: navTop + RankingNavRow.height + _sheetGap,
                // O raio recorta as linhas nos cantos da folha encaixada.
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppRadii.xl),
                  ),
                  child: RefreshIndicator(
                    color: AppColors.brand,
                    onRefresh: _refresh,
                    child: CustomScrollView(
                      controller: _scrollController,
                      physics: const AlwaysScrollableScrollPhysics(),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      // A folha pinta por cima do palco.
                      paintOrder: SliverPaintOrder.lastIsTop,
                      slivers: [
                        _stage(
                          entries: entries,
                          loading: entriesAsync.isLoading,
                          mode: filter.mode,
                        ),
                        SliverMainAxisGroup(
                          slivers: [
                            PinnedHeaderSliver(
                              child: RankingSheetHeader(
                                key: _sheetHeaderKey,
                                filter: filter,
                                sportLabel: sportLabel,
                                countLabel: entries == null
                                    ? null
                                    : rankingFieldLabel(
                                        filter: filter,
                                        entries: entries,
                                      ),
                                onModeChanged: (mode) => _setFilter(
                                  // Formato só existe no modo de duplas — um
                                  // "trio" preso no Individual esvaziaria a
                                  // lista, e a folha esconde a seção nesse
                                  // modo: ninguém veria por quê.
                                  filter.copyWith(
                                    mode: mode,
                                    format: RankingFormatFilter.all,
                                  ),
                                ),
                                onFilterChanged: _setFilter,
                                onOpenFilters: () =>
                                    openRankingFilters(context, ref),
                                horizontalPadding: side,
                              ),
                            ),
                            ..._sheetBody(
                              entriesAsync: entriesAsync,
                              entries: entries,
                              rows: rows,
                              filter: filter,
                              rowHeight: rowHeight,
                              side: side,
                              bottomPadding: bottomPadding,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: _dockSwitcher(
                  dockEntry == null || entries == null
                      ? null
                      : RankingDock(
                          entry: dockEntry,
                          total: entries.length,
                          change: rankingLastStageChange(dockEntry, entries),
                          onLocate: () => _scrollToEntry(
                            dockEntry,
                            rows,
                            rowHeight: rowHeight,
                          ),
                          onShare: () => _shareMyPosition(
                            entry: dockEntry,
                            entries: entries,
                            filter: filter,
                            sportCode: sportCode,
                          ),
                        ),
                ),
              ),
              Positioned(
                top: navTop,
                left: side,
                right: side,
                child: RankingNavRow(
                  eyebrow: '$sportLabel · '
                      '${filter.isGeneralMode ? 'Geral' : '${filter.year}'}',
                  searchOpen: _searchOpen,
                  searchController: _searchController,
                  onSearchToggle: _toggleSearch,
                  onHelp: () => context.pushNamed(
                    AppRouteNames.athleteHowItWorks,
                    queryParameters: const {'aba': 'ranking', 'de': 'ranking'},
                  ),
                  onShareRanking: () => showRankingShareSheet(context),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// O palco recua (encolhe e apaga) conforme a folha sobe por cima dele.
  Widget _stage({
    required List<RankingListEntry>? entries,
    required bool loading,
    required RankingListMode mode,
  }) {
    final still = MediaQuery.disableAnimationsOf(context);
    final stage = RankingStage(
      entries: podiumEntries(entries ?? const []),
      changeOf: (entry) => rankingLastStageChange(entry, entries ?? const []),
      loading: entries == null && loading,
      onEntryTap: (entry) => _openProfile(entry, mode),
    );
    return AnimatedBuilder(
      animation: _stageOpen,
      builder: (context, _) => SliverRankingBackdrop(
        extent: _dockOffset,
        childHeight: RankingStage.height,
        child: still
            ? stage
            : AnimatedBuilder(
                animation: _scrollController,
                child: stage,
                builder: (_, child) {
                  final offset = _scrollController.hasClients
                      ? _scrollController.offset
                      : 0.0;
                  final covered = 1 -
                      _stageOpen.value *
                          (1 - (offset / RankingStage.travel).clamp(0, 1));
                  return Opacity(
                    opacity: 1 - 0.6 * covered,
                    child: Transform.scale(
                      scale: 1 - 0.08 * covered,
                      alignment: const Alignment(0, -0.2),
                      child: child,
                    ),
                  );
                },
              ),
      ),
    );
  }

  /// A doca entra e sai com um fade curto (troca de recorte, busca).
  Widget _dockSwitcher(Widget? dock) {
    return AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : AppMotion.fast,
      child: dock ?? const SizedBox.shrink(),
    );
  }

  List<Widget> _sheetBody({
    required AsyncValue<List<RankingListEntry>> entriesAsync,
    required List<RankingListEntry>? entries,
    required List<RankingListEntry> rows,
    required RankingPageFilter filter,
    required double rowHeight,
    required double side,
    required double bottomPadding,
  }) {
    if (entries == null) {
      if (entriesAsync.isLoading) {
        return [
          _onSheet(
            SliverFixedExtentList.builder(
              itemExtent: rowHeight,
              itemCount: _skeletonRows,
              itemBuilder: (_, __) =>
                  RankingRowSkeleton(horizontalPadding: side),
            ),
          ),
          _SheetTail(minHeight: bottomPadding),
        ];
      }
      return [
        _SheetTail(
          minHeight: bottomPadding,
          child: AppErrorView(
            title: 'Não foi possível carregar',
            message: 'Não foi possível carregar o ranking.',
            onRetry: () => ref.invalidate(rankingListEntriesProvider),
          ),
        ),
      ];
    }
    if (entries.isEmpty || (_searchOpen && rows.isEmpty)) {
      return [
        _SheetTail(
          minHeight: bottomPadding,
          child: AppEmptyView(
            icon: Icons.leaderboard_outlined,
            title: 'Nenhum resultado encontrado',
            subtitle: _emptyMessage(filter),
          ),
        ),
      ];
    }
    if (rows.isEmpty) {
      return [
        _SheetTail(
          minHeight: bottomPadding,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: side),
            child: Text(
              'Por enquanto, só o pódio pontuou neste ranking.',
              textAlign: TextAlign.center,
              style: AppTypography.bodyM.copyWith(
                color: context.themeColors.onSurfaceMuted,
              ),
            ),
          ),
        ),
      ];
    }
    return [
      _onSheet(
        SliverFixedExtentList.builder(
          itemExtent: rowHeight,
          itemCount: rows.length,
          itemBuilder: (_, index) {
            final entry = rows[index];
            return RankingRow(
              key: ValueKey('ranking-row-${entry.rank}'),
              entry: entry,
              change: rankingLastStageChange(entry, entries),
              height: rowHeight,
              showDivider: index > 0,
              horizontalPadding: side,
              onTap: _profileTap(entry, filter.mode),
            );
          },
        ),
      ),
      _SheetTail(minHeight: bottomPadding),
    ];
  }

  String _emptyMessage(RankingPageFilter filter) {
    if (_searchQuery.isNotEmpty) {
      return 'Nenhum resultado para "$_searchQuery".';
    }
    if (filter.mode == RankingListMode.athletes) {
      return 'Nenhum atleta no ranking para este filtro.';
    }
    // Com filtro de trio+ ativo, "dupla" mentiria.
    return filter.format == RankingFormatFilter.all ||
            filter.format == RankingFormatFilter.dupla
        ? 'Nenhuma dupla no ranking para este filtro.'
        : 'Nenhuma equipe no ranking para este filtro.';
  }

  /// O fundo da folha por trás das linhas.
  Widget _onSheet(Widget sliver) => DecoratedSliver(
        decoration: BoxDecoration(color: context.themeColors.surfaceCard),
        sliver: sliver,
      );
}

/// O fim da folha: completa a tela quando a lista é curta (com [child] no
/// meio, se houver) e segue além dela, para o repique do iOS não mostrar o
/// palco por baixo.
class _SheetTail extends StatelessWidget {
  const _SheetTail({required this.minHeight, this.child});

  static const _bleed = 600.0;

  final double minHeight;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            bottom: -_bleed,
            child: ColoredBox(color: context.themeColors.surfaceCard),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: child == null
                ? const SizedBox.expand()
                : Padding(
                    padding: EdgeInsets.only(
                      top: AppSpacing.xxl,
                      bottom: minHeight,
                    ),
                    child: Center(child: child),
                  ),
          ),
        ],
      ),
    );
  }
}
