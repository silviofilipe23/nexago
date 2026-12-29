import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/friendly_error_message.dart';
import '../../../core/layout/nexa_content_width.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/ui/app_snackbar.dart';
import '../../../core/ui/app_status_views.dart';
import '../../arenas/domain/my_bookings_providers.dart';
import '../../arenas/domain/waitlist_providers.dart';
import '../../arenas/presentation/arena_booking_navigation.dart';
import '../../athlete_billing/application/athlete_billing_providers.dart';
import '../../schedule_plans/presentation/widgets/schedule_plans_entry_points.dart';
import '../../tournaments/data/my_tournament_registrations_repository.dart';
import '../../tournaments/domain/tournament_discovery_providers.dart';
import '../../tournaments/presentation/widgets/hub_mosaic/hub_mosaic_dock_clearance.dart';
import '../data/class_agenda_repository.dart';
import '../domain/agenda/agenda_clock_provider.dart';
import '../domain/agenda/agenda_pass_logic.dart';
import '../domain/agenda/athlete_agenda_models.dart';
import '../domain/agenda/athlete_agenda_providers.dart';
import '../domain/agenda/class_charge_payment_watch.dart';
import '../domain/athlete_notifications_providers.dart';
import '../domain/athlete_shell_providers.dart';
import 'widgets/agenda/agenda_card_decoration.dart';
import 'widgets/agenda_pass/agenda_blank_pass.dart';
import 'widgets/agenda_pass/agenda_item_navigation.dart';
import 'widgets/agenda_pass/agenda_next_column.dart';
import 'widgets/agenda_pass/agenda_pass_action_runner.dart';
import 'widgets/agenda_pass/agenda_pass_actions_bar.dart';
import 'widgets/agenda_pass/agenda_pass_carousel.dart';
import 'widgets/agenda_pass/agenda_pass_header.dart';
import 'widgets/agenda_pass/agenda_pass_palette.dart';
import 'widgets/agenda_pass/agenda_pass_strip.dart';
import 'widgets/agenda_pass/agenda_pendency_stack_data.dart';
import 'widgets/agenda_pass/agenda_sheet.dart';
import 'widgets/agenda_pass/agenda_sheet_peek.dart';
import 'widgets/agenda_pass/agenda_used_pass_sheet.dart';
import 'widgets/agenda_review_island/agenda_review_island.dart';
import 'widgets/agenda_review_island/agenda_review_island_host.dart';

/// Agenda do atleta ("B · Próximo"): a tela é o próximo compromisso, num
/// passe na cor do tipo, com a ação da hora no polegar. Para os lados passam
/// os outros compromissos; em cima fica o que precisa do atleta e, logo
/// abaixo, a ilha que convida a avaliar a última arena; de baixo sobe a
/// agenda inteira (Próximos e Histórico).
class AthleteAgendaPage extends ConsumerStatefulWidget {
  const AthleteAgendaPage({super.key});

  @override
  ConsumerState<AthleteAgendaPage> createState() => _AthleteAgendaPageState();
}

/// Respiro entre o fim da folha fechada e o topo da barra de abas.
const double _tabBarGap = 4;

/// Em tela grande o passe não estica: vira um cartão de até este tamanho.
const double _maxPassHeight = 520;
const double _maxContentWidth = 560;

const double _maxStripTextScale = 1.6;

/// Indicadores e barra de ações, que ficam colados embaixo do passe.
const double _deckChromeHeight = 100;

/// De quanto em quanto tempo a contagem do passe se atualiza.
const _clockTick = Duration(seconds: 20);

class _AthleteAgendaPageState extends ConsumerState<AthleteAgendaPage>
    with AgendaReviewIslandHost {
  final _sheet = DraggableScrollableController();

  /// 0 = folha fechada (espiando), 1 = agenda inteira aberta.
  final _sheetProgress = ValueNotifier<double>(0);
  bool _sheetOpen = false;
  double _sheetMin = 0;
  double _sheetMax = 1;

  PageController? _pager;

  /// A tela está virando o baralho (animação pedida por ela, ou um pulo para
  /// acompanhar a lista): quem passa pela frente não foi escolha do atleta.
  bool _turning = false;
  bool _syncing = false;

  /// Passe que o atleta deixou na frente. `null` = o próximo compromisso.
  String? _frontId;

  late DateTime _now;
  Timer? _clock;

  /// Espera de pagamento em curso: um resume novo substitui o anterior.
  int _paymentWatch = 0;
  late final AppLifecycleListener _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _now = ref.read(agendaClockProvider)();
    _clock = Timer.periodic(_clockTick, (_) => _readClock());
    _sheet.addListener(_onSheetMoved);
    _lifecycleListener = AppLifecycleListener(onResume: _onResume);
  }

  @override
  void dispose() {
    _clock?.cancel();
    _lifecycleListener.dispose();
    _sheet
      ..removeListener(_onSheetMoved)
      ..dispose();
    _sheetProgress.dispose();
    _pager?.dispose();
    super.dispose();
  }

  void _readClock() {
    if (!mounted) return;
    setState(() => _now = ref.read(agendaClockProvider)());
  }

  void _onSheetMoved() {
    void apply() {
      if (!mounted || !_sheet.isAttached) return;
      final span = _sheetMax - _sheetMin;
      final progress = span <= 0
          ? 0.0
          : ((_sheet.size - _sheetMin) / span).clamp(0.0, 1.0);
      _sheetProgress.value = progress;
      final open = progress > 0.5;
      if (open != _sheetOpen) setState(() => _sheetOpen = open);
    }

    // A folha também avisa no meio do layout (quando a altura dela muda, com
    // o teclado ou a tela girando): aí o estado só pode mudar depois dele.
    final building =
        SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks;
    if (building) {
      SchedulerBinding.instance.addPostFrameCallback((_) => apply());
    } else {
      apply();
    }
  }

  /// A folha saiu da árvore (erro ou carregamento): na volta ela nasce
  /// fechada, e a tela precisa saber disso.
  void _forgetSheet() {
    _sheetProgress.value = 0;
    if (_sheetOpen) setState(() => _sheetOpen = false);
  }

  void _moveSheet(double size) {
    if (!_sheet.isAttached) return;
    _sheet.animateTo(
      size,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  void _closeSheet() => _moveSheet(_sheetMin);

  /// Volta ao app: o passe da frente volta a ser o próximo compromisso e,
  /// com mensalidade online em aberto (pagou pelo inbox, pelo push ou pelo
  /// link do WhatsApp), relê na hora e segue relendo ~1 min, porque a baixa
  /// do webhook do Asaas pode chegar depois da volta. A agenda vive no
  /// `IndexedStack` do shell, então ouve todo resume.
  void _onResume() {
    _showNext();
    final open = ref.read(myClassChargesProvider).valueOrNull ?? const [];
    final watched = classChargesAwaitingOnlinePayment(open);
    if (watched.isEmpty) return;
    ref.invalidate(myClassChargesProvider);
    _watchClassPayment(
      watched,
      professorChargeIds: {
        for (final c in open)
          if (c.isProfessorCharge) c.chargeId,
      },
    );
  }

  Future<void> _watchClassPayment(
    Set<String> watched, {
    Set<String> professorChargeIds = const {},
  }) async {
    final run = ++_paymentWatch;
    bool stale() => !mounted || run != _paymentWatch;
    final paid = await watchClassChargesPaid(
      watched: watched,
      fetch: ref.read(classAgendaRepositoryProvider).fetchMyCharges,
      isCancelled: stale,
    );
    if (paid.isEmpty || stale() || !mounted) return;
    ref.invalidate(myClassChargesProvider);
    // Pagou o professor independente: a tela de confirmação (B17) no lugar
    // do aviso, porque ela traz o comprovante.
    final professorPaid = paid.where(professorChargeIds.contains);
    if (professorPaid.isNotEmpty) {
      context.push(
        AppRoutes.lessonPaymentConfirmed.replaceAll(
          ':chargeId',
          Uri.encodeComponent(professorPaid.first),
        ),
      );
      return;
    }
    showAppSnackBar(
      context,
      paid.length == 1
          ? 'Pagamento da mensalidade confirmado.'
          : 'Pagamento das mensalidades confirmado.',
    );
  }

  Future<void> _refresh() async {
    refreshAthleteBilling(ref);
    ref.invalidate(myBookingsStreamProvider);
    ref.invalidate(discoveryTournamentsProvider);
    ref.invalidate(myTournamentRegistrationsProvider);
    _readClock();
    try {
      await ref.read(myBookingsStreamProvider.future);
    } catch (_) {
      // O erro aparece na própria tela, pelo estado do provider.
    }
  }

  /// O passe da frente volta a ser o próximo compromisso.
  void _showNext() {
    if (!mounted) return;
    setState(() {
      _frontId = null;
      _now = ref.read(agendaClockProvider)();
    });
  }

  int _frontIndex(AgendaPassDeck deck) {
    final id = _frontId;
    if (id != null) {
      final index = deck.items.indexWhere((i) => i.id == id);
      if (index >= 0) return index;
    }
    return deck.initialIndex;
  }

  /// Leva o baralho ao passe [index] quando ele não está lá (a lista mudou,
  /// o relógio andou ou o atleta escolheu uma linha da agenda).
  void _syncPager(int index) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final pager = _pager;
      if (!mounted || _turning || pager == null || !pager.hasClients) return;
      if (pager.page?.round() == index) return;
      _syncing = true;
      pager.jumpToPage(index);
      _syncing = false;
    });
  }

  /// Vira o baralho até o passe [index], animando.
  void _turnTo(int index) {
    _turning = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final pager = _pager;
      final canTurn =
          mounted &&
          pager != null &&
          pager.hasClients &&
          pager.page?.round() != index;
      if (canTurn) {
        await pager.animateToPage(
          index,
          duration: const Duration(milliseconds: 360),
          curve: Curves.easeOutCubic,
        );
      }
      _turning = false;
    });
  }

  /// `null` quando o passe é o próximo compromisso: assim a tela continua
  /// acompanhando o relógio, em vez de ficar presa nele.
  String? _pinFor(AgendaPassDeck deck, int index) =>
      index == deck.initialIndex ? null : deck.items[index].id;

  void _bringForward(AthleteAgendaItem item, AgendaPassDeck deck) {
    _closeSheet();
    final index = deck.items.indexWhere((i) => i.id == item.id);
    if (index < 0) return;
    setState(() => _frontId = _pinFor(deck, index));
    _turnTo(index);
  }

  /// Toque numa linha do Histórico: o que ainda tem placar ou story para
  /// oferecer abre o passe usado; o resto vai direto ao detalhe.
  void _openPast(AthleteAgendaItem item) {
    if (agendaItemHasAfterActions(item, now: _now)) {
      showAgendaUsedPassSheet(context, item: item, now: _now);
      return;
    }
    openAgendaItemDetail(context, item);
  }

  void _onBlankPassAction(AgendaBlankPassKind kind) {
    switch (kind) {
      case AgendaBlankPassKind.rentals:
        openDiscoverReservarTab(context, ref: ref);
      case AgendaBlankPassKind.tournaments:
        openDiscoverCompeteTab(context, ref: ref);
      case AgendaBlankPassKind.classes:
        context.pushNamed(AppRouteNames.athleteTrainings);
      case AgendaBlankPassKind.friendly:
        context.pushNamed(AppRouteNames.friendlyMatchHub);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bookingsAsync = ref.watch(myBookingsStreamProvider);
    // Só mantém o snapshot das mensalidades em aberto para a espera de
    // pagamento do [_onResume]; elas aparecem em "Precisa de você".
    ref.watch(myClassChargesProvider);
    final onAgendaTab =
        ref.watch(athleteShellTabIndexProvider) == athleteShellAgendaTabIndex;
    // Saiu da aba: na volta, a Agenda abre de novo no próximo compromisso.
    ref.listen(athleteShellTabIndexProvider, (previous, next) {
      if (previous != athleteShellAgendaTabIndex) return;
      if (_sheet.isAttached) _sheet.jumpTo(_sheetMin);
      _showNext();
    });
    // Com erro, a tela de erro fica no lugar mesmo havendo dado antigo.
    final hasAgenda = bookingsAsync.hasValue && !bookingsAsync.hasError;
    ref.listen(myBookingsStreamProvider, (_, next) {
      if (!next.hasValue || next.hasError) _forgetSheet();
    });
    final topInset = MediaQuery.paddingOf(context).top;

    return SafeArea(
      top: false,
      bottom: false,
      child: ColoredBox(
        color: context.themeColors.canvas,
        child: hasAgenda
            ? _buildAgenda(context, onAgendaTab: onAgendaTab)
            : Padding(
                padding: EdgeInsets.only(top: topInset),
                child: _buildWaiting(bookingsAsync),
              ),
      ),
    );
  }

  Widget _buildWaiting(AsyncValue<Object?> bookings) {
    final error = bookings.error;
    if (error == null) {
      return const AppLoadingView(message: 'Carregando agenda...');
    }
    return AppErrorView(
      title: 'Não foi possível carregar agenda',
      message: friendlyErrorMessage(
        error,
        action: 'Não foi possível carregar a agenda',
        logReason: 'agenda:carregar',
      ),
      onRetry: () => ref.invalidate(myBookingsStreamProvider),
    );
  }

  Widget _buildAgenda(BuildContext context, {required bool onAgendaTab}) {
    final holdsBack = _sheetOpen && onAgendaTab;
    return PopScope(
      // Com a agenda inteira aberta, "voltar" fecha a folha.
      canPop: !holdsBack,
      onPopInvokedWithResult: (didPop, _) {
        // O aviso chega a todas as abas: só age quem segurou o voltar.
        if (!didPop && holdsBack) _closeSheet();
      },
      // A tela não rola como as outras abas: a barra de abas não encolhe
      // aqui (a folha conta com a altura dela).
      child: NotificationListener<ScrollNotification>(
        onNotification: (_) => true,
        child: NexaContentWidth(
          maxWidth: _maxContentWidth,
          // A casca não repassa a altura da barra de abas ao conteúdo: vale
          // o topo medido da cápsula, como no Hub.
          child: HubMosaicDockClearance(
            builder: (context, clearance) =>
                _buildBody(context, clearance + _tabBarGap),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, double tabBarInset) {
    final padding = MediaQuery.paddingOf(context);
    // Teclado aberto (busca da folha): a tela já encolheu e a barra de abas
    // ficou atrás dele, então não há o que desviar embaixo.
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final bottomInset = keyboardOpen ? 0.0 : tabBarInset;
    final allItems = ref.watch(athleteAgendaItemsProvider).allItems;
    final deck = buildAgendaPassDeck(allItems, now: _now);
    final frontIndex = _frontIndex(deck);
    final front = deck.isEmpty ? null : deck.items[frontIndex];
    if (front != null) {
      _pager ??= PageController(initialPage: frontIndex);
      _syncPager(frontIndex);
    }
    final peekHeight =
        agendaSheetPeekContentHeight(MediaQuery.textScalerOf(context)) +
        bottomInset;

    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        final stripTop = padding.top + 6;
        // Com o teclado a tira some: o espaço dela vai para os resultados.
        final sheetTop = keyboardOpen
            ? stripTop
            : stripTop + AgendaPassStrip.height + 10;
        final sheetMax = math.max(peekHeight + 1, height - sheetTop);
        _sheetMin = peekHeight / height;
        _sheetMax = sheetMax / height;

        return Stack(
          children: [
            // Com chave: a tira entra e sai, e sem ela a folha seria recriada
            // (e o controle dela ficaria preso à folha antiga).
            Positioned.fill(
              key: const ValueKey('agenda-next'),
              child: _FadeWithSheet(
                progress: _sheetProgress,
                child: _buildNext(
                  context,
                  deck,
                  front,
                  constraints.biggest,
                  peekHeight,
                ),
              ),
            ),
            if (front != null)
              Positioned(
                key: const ValueKey('agenda-strip'),
                top: stripTop,
                left: 12,
                right: 12,
                child: Offstage(
                  offstage: keyboardOpen,
                  child: _FadeWithSheet(
                    progress: _sheetProgress,
                    reversed: true,
                    // A tira tem altura fixa: fonte gigante não cabe nela.
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: _maxStripTextScale,
                      child: AgendaPassStrip(
                        item: front,
                        now: _now,
                        onTap: _closeSheet,
                      ),
                    ),
                  ),
                ),
              ),
            Positioned.fill(
              key: const ValueKey('agenda-sheet'),
              child: AgendaSheet(
                controller: _sheet,
                peekHeight: peekHeight,
                maxHeight: sheetMax,
                allItems: allItems,
                now: _now,
                peekItem: agendaPassPeekItem(deck, frontIndex),
                bottomInset: bottomInset,
                onPickUpcoming: (item) => _bringForward(item, deck),
                onOpenItem: _openPast,
                onRowAction: (item, kind) =>
                    runAgendaPassAction(context, ref, item, kind),
                onSubscribeCalendar: () =>
                    context.pushNamed(AppRouteNames.athleteCalendarSync),
                upcomingFooter: const [MySchedulePlansAgendaTile()],
                onReserveCourt: () =>
                    openDiscoverReservarTab(context, ref: ref),
              ),
            ),
          ],
        );
      },
    );
  }

  /// O topo, a pilha, a ilha, o baralho e as ações. Em tela baixa demais para o
  /// passe, a coluna ganha altura mínima e rola por baixo da folha.
  Widget _buildNext(
    BuildContext context,
    AgendaPassDeck deck,
    AthleteAgendaItem? front,
    Size size,
    double peekHeight,
  ) {
    final onAgendaTab =
        ref.watch(athleteShellTabIndexProvider) == athleteShellAgendaTabIndex;
    final hasPendencies = ref.watch(
      agendaPendencyStackProvider.select((data) => !data.isEmpty),
    );
    final heights = AgendaNextHeights.of(
      context,
      peekHeight: peekHeight,
      hasPendencies: hasPendencies,
    );
    final islandMetrics = agendaReviewIslandMetricsOf(
      context,
      width: size.width - kAgendaNextSideMargin * 2,
      belowPendencies: hasPendencies,
    );
    final islandExtent = agendaReviewIslandExtent(reviewIsland, islandMetrics);

    return _buildScroll(
      heights.topInset,
      AgendaNextColumn(
        screenHeight: size.height,
        heights: heights,
        islandExtent: islandExtent,
        header: _buildHeader(context),
        island: AgendaReviewIsland(
          controller: reviewIsland,
          metrics: islandMetrics,
          now: _now,
          capsuleKey: reviewCapsuleKey,
          wink: onAgendaTab,
          // Tela que rola: para cima é rolagem.
          allowSwipeUp: size.height >= heights.withIsland(islandExtent),
          onRate: rateFromIsland,
        ),
        pass: _buildPass(context, deck, front),
      ),
    );
  }

  Widget _buildScroll(double topInset, Widget column) => RefreshIndicator(
    onRefresh: _refresh,
    color: AppColors.brand,
    edgeOffset: topInset,
    child: SingleChildScrollView(
      controller: ref
          .watch(athleteShellScrollRegistryProvider)
          .controllerFor(athleteShellAgendaTabIndex),
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      child: column,
    ),
  );

  Widget _buildHeader(BuildContext context) {
    final waitlist = ref.watch(myWaitlistViewProvider);
    return AgendaPassHeader(
      today: _now,
      unreadNotificationCount: ref.watch(
        athleteUnreadNotificationsCountProvider,
      ),
      onNotificationsTap: () =>
          context.pushNamed(AppRouteNames.athleteNotifications),
      waitlistActiveCount: waitlist.activeCount,
      waitlistHasOffer: waitlist.hasOffer,
      onWaitlistTap: () => context.pushNamed(AppRouteNames.athleteWaitlist),
    );
  }

  Widget _buildPass(
    BuildContext context,
    AgendaPassDeck deck,
    AthleteAgendaItem? front,
  ) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(
        maxHeight: _maxPassHeight + _deckChromeHeight,
      ),
      child: front == null
          ? AgendaBlankPassCarousel(onAction: _onBlankPassAction)
          : _buildDeck(context, deck, front),
    ),
  );

  Widget _buildDeck(
    BuildContext context,
    AgendaPassDeck deck,
    AthleteAgendaItem front,
  ) {
    final pager = _pager;
    if (pager == null) return const SizedBox.shrink();
    final frontIndex = deck.items.indexOf(front);
    final accent = agendaCardAccent(
      agendaPassKindColor(front.kind),
      isDark: context.themeColors.isDark,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: AgendaPassCarousel(
            controller: pager,
            items: deck.items,
            now: _now,
            onPageChanged: (index) {
              // Só o gesto do atleta escolhe o passe da frente.
              if (_syncing || _turning) return;
              if (index < 0 || index >= deck.items.length) return;
              setState(() => _frontId = _pinFor(deck, index));
            },
            onOpen: (item) => openAgendaItemDetail(context, item),
          ),
        ),
        if (deck.items.length > 1)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: AgendaPassIndicators(
              count: deck.items.length,
              current: frontIndex,
              activeColor: accent,
              onSelect: (index) => _bringForward(deck.items[index], deck),
            ),
          )
        else
          const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: AgendaPassActionsBar(item: front, now: _now),
        ),
      ],
    );
  }
}

/// Some conforme a folha sobe ([reversed]: aparece). Fora de vista, não
/// recebe toque nem é lido pelo leitor de tela.
class _FadeWithSheet extends StatelessWidget {
  const _FadeWithSheet({
    required this.progress,
    required this.child,
    this.reversed = false,
  });

  final ValueNotifier<double> progress;
  final Widget child;
  final bool reversed;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: progress,
      child: child,
      builder: (context, value, child) {
        final opacity = reversed ? value : 1 - value;
        final hidden = opacity < 0.5;
        return IgnorePointer(
          ignoring: hidden,
          child: ExcludeSemantics(
            excluding: hidden,
            child: Opacity(opacity: opacity, child: child),
          ),
        );
      },
    );
  }
}
