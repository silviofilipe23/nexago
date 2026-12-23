import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../data/tournament_inscriptions_repository.dart';
import '../../../domain/discovery_spotlight_models.dart';
import 'spotlight_action_bar.dart';
import 'spotlight_backdrop.dart';
import 'spotlight_detail_panel.dart';
import 'spotlight_pager.dart';
import 'spotlight_poster_card.dart';

/// Modo pôster da tela "Torneios e ligas": um baralho de capas no alto, o
/// detalhe do item atual embaixo e a ação principal ao alcance do polegar.
///
/// O índice é controlado por quem usa: arrastar, tocar num vizinho ou nas
/// setas só avisa por [onIndexChanged], e o baralho segue o [index] recebido.
class SpotlightStageView extends StatefulWidget {
  const SpotlightStageView({
    super.key,
    required this.items,
    required this.index,
    required this.onIndexChanged,
    required this.onOpenItem,
    required this.onToggleMode,
    required this.topInset,
    this.notice,
  });

  final List<SpotlightItem> items;
  final int index;
  final ValueChanged<int> onIndexChanged;
  final ValueChanged<SpotlightItem> onOpenItem;
  final VoidCallback onToggleMode;

  /// Altura ocupada pela barra superior, área segura incluída.
  final double topInset;

  /// Aviso curto acima do painel (ex.: as ligas não carregaram).
  final Widget? notice;

  @override
  State<SpotlightStageView> createState() => _SpotlightStageViewState();
}

class _SpotlightStageViewState extends State<SpotlightStageView> {
  /// Pôster de 318 mais o vão de 12, numa tela de 390: os vizinhos aparecem.
  static const double _pageWidthFactor = 330 / 390;

  /// No tablet o pôster não cresce além disso; sobram mais vizinhos à vista.
  static const double _maxPageExtent = 432;
  static const double _posterGap = 12;

  /// O baralho ocupa 404 de 844 no desenho.
  static const double _deckHeightFactor = 404 / 844;
  static const double _minDeckHeight = 150;
  static const double _maxDeckHeight = 460;

  /// Abaixo desta altura (celular deitado) não cabem baralho e painel: a
  /// tela inteira rola e o painel aparece logo abaixo do baralho.
  static const double _scrollBelowHeight = 480;
  static const double _maxShortDeckHeight = 260;

  /// Espaço que o painel precisa para não rolar, na escala 1x.
  static const double _panelComfortHeight = 204;
  static const double _contentMaxWidth = 480;
  static const double _pagerGap = 4;
  static const double _actionGap = 12;
  static const double _bottomMargin = AppSpacing.xxl;

  static const double _neighborScaleDrop = 0.06;
  static const double _neighborVeil = 0.3;
  static const Duration _pageMotion = Duration(milliseconds: 320);

  PageController? _controller;
  double _viewportFraction = _pageWidthFactor;

  /// Ligado enquanto o baralho se move para alcançar o [widget.index]: as
  /// páginas por onde ele passa não são escolha de ninguém.
  bool _isSyncing = false;

  int get _safeIndex =>
      widget.items.isEmpty ? 0 : widget.index.clamp(0, widget.items.length - 1);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final width = MediaQuery.sizeOf(context).width;
    final fraction = width <= 0
        ? _pageWidthFactor
        : math.min(_pageWidthFactor, _maxPageExtent / width);
    final current = _controller;
    if (current != null && (fraction - _viewportFraction).abs() < 0.001) {
      return;
    }
    _viewportFraction = fraction;
    _controller = PageController(
      initialPage: _safeIndex,
      viewportFraction: fraction,
    );
    if (current != null) {
      // O PageView ainda está preso ao antigo até o próximo quadro.
      WidgetsBinding.instance.addPostFrameCallback((_) => current.dispose());
    }
  }

  @override
  void didUpdateWidget(SpotlightStageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final sameDeck = _hasSameIds(oldWidget.items, widget.items);
    if (sameDeck && oldWidget.index == widget.index) return;
    _isSyncing = true;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _syncPage(animate: sameDeck),
    );
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  static bool _hasSameIds(List<SpotlightItem> a, List<SpotlightItem> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id) return false;
    }
    return true;
  }

  void _syncPage({required bool animate}) {
    final controller = _controller;
    if (!mounted || controller == null || !controller.hasClients) {
      _isSyncing = false;
      return;
    }
    final target = _safeIndex;
    final current = controller.page?.round() ?? target;
    if (current == target) {
      _isSyncing = false;
      return;
    }
    final isNeighbor = (current - target).abs() == 1;
    if (!animate || !isNeighbor || MediaQuery.disableAnimationsOf(context)) {
      controller.jumpToPage(target);
      _isSyncing = false;
      return;
    }
    controller
        .animateToPage(target, duration: _pageMotion, curve: AppMotion.curve)
        .whenComplete(() => _isSyncing = false);
  }

  void _onPageChanged(int page) {
    if (_isSyncing || page == widget.index) return;
    widget.onIndexChanged(page);
  }

  /// Quando a rolagem para, o centro do baralho tem de ser o item do painel.
  /// Um toque no meio da animação pode devolver o baralho à página anterior
  /// sem que `onPageChanged` dispare.
  void _reconcileAfterScroll() {
    final page = _controller?.page?.round();
    if (_isSyncing || page == null || page == _safeIndex) return;
    if (page < 0 || page >= widget.items.length) return;
    widget.onIndexChanged(page);
  }

  /// Torneios do item atual e dos vizinhos: manter a contagem viva deles
  /// aberta evita reabrir a leitura (e piscar o número) a cada troca.
  List<String> _nearbyTournamentIds(int index) => [
        for (var i = index - 1; i <= index + 1; i++)
          if (i >= 0 && i < widget.items.length)
            if (widget.items[i].kind == SpotlightItemKind.tournament)
              if (widget.items[i].tournament case final tournament?)
                tournament.id,
      ];

  void _onPosterTap(int page) {
    if (page == _safeIndex) {
      widget.onOpenItem(widget.items[page]);
      return;
    }
    widget.onIndexChanged(page);
  }

  /// Posição do pôster em relação ao centro: 0 no centro, -1 para o vizinho
  /// da esquerda (ou além) e 1 para o da direita.
  double _offsetFromCenter(int page) {
    final controller = _controller;
    final position = controller != null && controller.hasClients
        ? controller.position
        : null;
    final center = position != null && position.haveDimensions
        ? controller?.page ?? _safeIndex.toDouble()
        : _safeIndex.toDouble();
    return (page - center).clamp(-1.0, 1.0);
  }

  double _deckHeight(double available, double safeBottom) {
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final fixed = widget.topInset +
        SpotlightPager.height +
        _pagerGap * 2 +
        _actionGap +
        SpotlightActionBar.buttonHeight +
        _bottomMargin +
        safeBottom;
    final leftForDeck = available - fixed - _panelComfortHeight * textScale;
    return math
        .min(available * _deckHeightFactor, leftForDeck)
        .clamp(_minDeckHeight, _maxDeckHeight);
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    if (items.isEmpty) return const SizedBox.shrink();

    final index = _safeIndex;
    final current = items[index];
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final notice = widget.notice;

    final pager = _Centered(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        child: SpotlightPager(
          index: index,
          count: items.length,
          onPrevious: index > 0 ? () => widget.onIndexChanged(index - 1) : null,
          onNext: index < items.length - 1
              ? () => widget.onIndexChanged(index + 1)
              : null,
        ),
      ),
    );
    final panel = Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (notice != null) ...[
            notice,
            const SizedBox(height: AppSpacing.md),
          ],
          AnimatedSwitcher(
            duration: reduceMotion ? Duration.zero : AppMotion.base,
            layoutBuilder: (currentChild, previousChildren) => Stack(
              alignment: Alignment.topCenter,
              children: [
                ...previousChildren,
                if (currentChild != null) currentChild,
              ],
            ),
            child: SpotlightDetailPanel(
              key: ValueKey(current.id),
              item: current,
            ),
          ),
        ],
      ),
    );
    final action = _Centered(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
        child: SpotlightActionBar(
          item: current,
          onOpen: () => widget.onOpenItem(current),
          onToggleMode: widget.onToggleMode,
          onPhoto: context.themeColors.isDark,
        ),
      ),
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(child: SpotlightBackdrop(item: current)),
        _LiveCountsKeeper(tournamentIds: _nearbyTournamentIds(index)),
        LayoutBuilder(
          builder: (context, constraints) {
            final available = constraints.maxHeight;
            final isShort = available < _scrollBelowHeight;
            final deck = SizedBox(
              height: isShort
                  ? (available - widget.topInset - AppSpacing.lg).clamp(
                      _minDeckHeight,
                      _maxShortDeckHeight,
                    )
                  : _deckHeight(available, safeBottom),
              child: Semantics(
                container: true,
                label: 'Torneios e ligas em pôster',
                child: _buildDeck(items, index),
              ),
            );
            final children = [
              SizedBox(height: widget.topInset),
              deck,
              const SizedBox(height: _pagerGap),
              pager,
              const SizedBox(height: _pagerGap),
              if (isShort)
                _Centered(child: panel)
              else
                Expanded(
                  child: _Centered(child: SingleChildScrollView(child: panel)),
                ),
              const SizedBox(height: _actionGap),
              action,
              SizedBox(height: _bottomMargin + safeBottom),
            ];
            return isShort
                ? SingleChildScrollView(child: Column(children: children))
                : Column(children: children);
          },
        ),
      ],
    );
  }

  Widget _buildDeck(List<SpotlightItem> items, int index) {
    final controller = _controller;
    if (controller == null) return const SizedBox.shrink();
    final veil = context.themeColors.canvas;

    return NotificationListener<ScrollEndNotification>(
      onNotification: (_) {
        _reconcileAfterScroll();
        return false;
      },
      child: PageView.builder(
        controller: controller,
        itemCount: items.length,
        onPageChanged: _onPageChanged,
        clipBehavior: Clip.none,
        itemBuilder: (context, page) {
          final item = items[page];
          return Padding(
            key: ValueKey(item.id),
            padding: const EdgeInsets.symmetric(horizontal: _posterGap / 2),
            child: AnimatedBuilder(
              animation: controller,
              builder: (context, poster) {
                final offset = _offsetFromCenter(page);
                final distance = offset.abs();
                return Transform.scale(
                  scale: 1 - _neighborScaleDrop * distance,
                  // Encolhe em direção ao centro: o vão entre os pôsteres não
                  // cresce e o vizinho continua aparecendo na borda.
                  alignment: Alignment(-offset, 0),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (poster != null) poster,
                      if (distance > 0)
                        IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: veil.withValues(
                                alpha: _neighborVeil * distance,
                              ),
                              borderRadius: AppRadii.xlAll,
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
              child: SpotlightPosterCard(
                item: item,
                isCurrent: page == index,
                onTap: () => _onPosterTap(page),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Mantém aberta a contagem viva de inscritos dos torneios informados.
class _LiveCountsKeeper extends ConsumerWidget {
  const _LiveCountsKeeper({required this.tournamentIds});

  final List<String> tournamentIds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    for (final id in tournamentIds) {
      ref.watch(tournamentCategoryEnrollmentCountsProvider(id));
    }
    return const SizedBox.shrink();
  }
}

/// Mantém pager, painel e ação numa coluna de leitura no tablet.
class _Centered extends StatelessWidget {
  const _Centered({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: _SpotlightStageViewState._contentMaxWidth,
        ),
        child: child,
      ),
    );
  }
}
