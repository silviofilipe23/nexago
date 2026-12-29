import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/layout/nexa_content_width.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/ui/shell_scroll_registry.dart';
import '../../tournaments/presentation/widgets/hub_mosaic/hub_mosaic_dock_clearance.dart';
import '../domain/athlete_shell_providers.dart';
import '../domain/home_pile/home_pile_card.dart';
import '../domain/home_pile/home_pile_logic.dart';
import '../domain/home_pile/home_pile_providers.dart';
import '../domain/home_pile/home_pile_session.dart';
import 'widgets/athlete_home/athlete_home_top_bar.dart';
import 'widgets/home_pile/home_pile_dock.dart';
import 'widgets/home_pile/home_pile_page_aura.dart';
import 'widgets/home_pile/home_pile_page_deck.dart';
import 'widgets/home_pile/home_pile_page_top_bar.dart';
import 'widgets/home_pile/home_pile_shelf.dart';
import 'widgets/home_pile/home_pile_stack.dart';

/// Início do atleta: uma pilha com o que pede atenção agora, um cartão por
/// assunto, e a prateleira embaixo com o resto. A tela não rola.
class AthleteHomePage extends ConsumerStatefulWidget {
  const AthleteHomePage({super.key});

  @override
  ConsumerState<AthleteHomePage> createState() => _AthleteHomePageState();
}

class _AthleteHomePageState extends ConsumerState<AthleteHomePage> {
  final _shelf = HomePileShelfController();
  final _stack = HomePileStackController();
  late final ShellScrollRegistry _registry = ref.read(
    athleteShellScrollRegistryProvider,
  );

  /// Entrou em "Tudo em dia": a prateleira sobe assim que o último cartão sair
  /// e houver o que mostrar nela.
  bool _wantsShelf = false;

  /// Aberta, a prateleira ainda deixa o "Tudo em dia" à vista. Vem do layout.
  bool _shelfLeavesTitle = false;

  @override
  void initState() {
    super.initState();
    _shelf.isOpen.addListener(_onShelfToggled);
    _stack.isClear.addListener(_openShelfWhenReady);
    _registry.topRequestsOf(athleteShellHomeTabIndex).addListener(_backToPile);
    ref.listenManual(homePileProvider, _onPileChanged, fireImmediately: true);
    ref.listenManual(athleteShellTabIndexProvider, (_, index) {
      // Vinda compacta de outra aba, a barra não voltaria: aqui nada rola.
      if (index == athleteShellHomeTabIndex) _registry.tabBarCollapse.expand();
    });
  }

  @override
  void dispose() {
    _registry
        .topRequestsOf(athleteShellHomeTabIndex)
        .removeListener(_backToPile);
    _shelf.dispose();
    _stack.dispose();
    super.dispose();
  }

  /// Retoque na aba Início.
  void _backToPile() {
    _shelf.close();
    _stack.collapse();
  }

  void _onShelfToggled() {
    if (_shelf.isOpen.value) _stack.collapse();
  }

  void _onPileChanged(HomePile? before, HomePile after) {
    final session = ref.read(homePileSessionProvider.notifier);
    homePileAnsweredTrainings(
      before?.cards ?? const [],
      after.cards,
    ).forEach(session.acknowledge);

    if (before?.phase == after.phase) return;
    if (after.phase == HomePilePhase.allClear) {
      _wantsShelf = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openShelfWhenReady();
      });
    } else if (before?.phase == HomePilePhase.allClear) {
      // Chegou assunto novo: ele é a primeira coisa a ver.
      _wantsShelf = false;
      _shelf.close();
    }
  }

  void _openShelfWhenReady() {
    if (!_wantsShelf || !_stack.isClear.value) return;
    if (!ref.read(homePileShelfHasContentProvider(false))) return;
    _wantsShelf = false;
    if (_shelfLeavesTitle) _shelf.open();
  }

  @override
  Widget build(BuildContext context) {
    final pile = ref.watch(homePileProvider);
    final hasShelfProvider = homePileShelfHasContentProvider(pile.isNewAccount);
    final hasShelf = ref.watch(hasShelfProvider);
    ref.listen(hasShelfProvider, (_, _) => _openShelfWhenReady());

    return ColoredBox(
      color: context.themeColors.canvas,
      child: SafeArea(
        top: false,
        bottom: false,
        // A barra de abas encolhe com a rolagem da página, e esta não rola:
        // passar os cartões da prateleira não pode mexer nela.
        child: NotificationListener<ScrollNotification>(
          onNotification: (_) => true,
          child: HubMosaicDockClearance(
            builder: (context, clearance) => LayoutBuilder(
              builder: (context, box) => _layers(
                context,
                pile,
                _PageLayout.of(
                  context,
                  size: box.biggest,
                  clearance: clearance,
                  hasShelf: hasShelf,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// O topo fica fora do véu; a prateleira pode cobri-lo em tela baixa.
  Widget _layers(BuildContext context, HomePile pile, _PageLayout layout) {
    _shelfLeavesTitle = layout.shelfLeavesTitle;
    final onHomeTab = ref.watch(
      athleteShellTabIndexProvider.select(
        (index) => index == athleteShellHomeTabIndex,
      ),
    );
    return Stack(
      children: [
        Positioned.fill(child: HomePilePageAura(tone: _auraOf(pile))),
        Positioned(
          left: HomePileShelfMetrics.sideInset,
          right: layout.shelfLeft == 0
              ? HomePileShelfMetrics.sideInset
              : layout.shelfWidth + _PageLayout._sideGap,
          top: layout.deckTop,
          height: layout.deckHeight,
          child: NexaContentWidth(
            // Noutra aba a página segue montada: a borda do Focus não precisa
            // animar para ninguém.
            child: TickerMode(
              enabled: onHomeTab,
              child: HomePilePageDeck(pile: pile, stack: _stack, shelf: _shelf),
            ),
          ),
        ),
        if (pile.phase != HomePilePhase.allClear)
          Positioned.fill(child: HomePileShelfScrim(controller: _shelf)),
        const Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: HomePilePageTopBar(),
        ),
        Positioned.fill(
          left: layout.shelfLeft,
          child: HomePileShelf(controller: _shelf, hideNews: pile.isNewAccount),
        ),
        Positioned(
          left: layout.shelfLeft,
          right: 0,
          bottom: layout.dockBottom,
          child: HomePileDock(
            onReserveTap: () => openCourtBookingTab(ref.read),
          ),
        ),
      ],
    );
  }

  static HomePileTone _auraOf(HomePile pile) => switch (pile.phase) {
    HomePilePhase.allClear => HomePileTone.good,
    _ => pile.front?.tone ?? HomePileTone.neutral,
  };
}

/// Onde cada parte da Início fica numa área.
class _PageLayout {
  const _PageLayout({
    required this.deckTop,
    required this.deckHeight,
    required this.dockBottom,
    required this.shelfLeavesTitle,
    this.shelfLeft = 0,
    this.shelfWidth = 0,
  });

  factory _PageLayout.of(
    BuildContext context, {
    required Size size,
    required double clearance,
    required bool hasShelf,
  }) {
    final top =
        MediaQuery.paddingOf(context).top + AthleteHomeTopBar.height + _topGap;
    final resting = HomePileShelfMetrics.restingExtentOf(
      context,
      clearance: clearance,
      hasShelf: hasShelf,
    );
    final deckHeight = size.height - resting - _shelfGap - top;
    if (deckHeight < _minDeckHeight && size.width >= _sideBySideWidth) {
      return _PageLayout._sideBySide(
        size: size,
        top: top,
        clearance: clearance,
      );
    }
    final open = HomePileShelfMetrics.of(
      context,
      width: size.width,
      height: size.height,
      clearance: clearance,
    ).openExtent;
    return _PageLayout(
      deckTop: top,
      // Baixo e estreito demais: em vez de espremer, o pé do cartão passa por
      // baixo da prateleira.
      deckHeight: math.max(_minDeckHeight, deckHeight),
      dockBottom: HomePileShelfMetrics.dockBottom(clearance),
      shelfLeavesTitle: size.height - open - top >= _titleHeight,
    );
  }

  /// Celular deitado: a prateleira e a doca vão para o lado, e o cartão fica
  /// com a altura toda.
  factory _PageLayout._sideBySide({
    required Size size,
    required double top,
    required double clearance,
  }) => _PageLayout(
    deckTop: top,
    deckHeight: math.max(
      _minSideDeckHeight,
      size.height - clearance - _topGap - top,
    ),
    dockBottom: HomePileShelfMetrics.dockBottom(clearance),
    shelfLeavesTitle: true,
    shelfLeft: size.width / 2,
    shelfWidth: size.width / 2,
  );

  static const double _topGap = 8;
  static const double _shelfGap = 14;
  static const double _minDeckHeight = 200;
  static const double _minSideDeckHeight = 160;
  static const double _sideBySideWidth = 520;
  static const double _sideGap = 12;

  /// "Tudo em dia" com a linha de apoio.
  static const double _titleHeight = 100;

  final double deckTop;
  final double deckHeight;
  final double dockBottom;
  final bool shelfLeavesTitle;

  /// Zero com a prateleira embaixo da pilha, na largura toda.
  final double shelfLeft;
  final double shelfWidth;
}
