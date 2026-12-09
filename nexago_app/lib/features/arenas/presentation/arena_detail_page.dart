import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/auth/auth_providers.dart';
import '../../../core/deep_link/app_domains.dart';
import '../../../core/errors/friendly_error_message.dart';
import '../../../core/location/user_location_providers.dart';
import '../../../core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import '../../../core/ui/app_snackbar.dart';
import '../../../core/ui/app_status_views.dart';
import '../../../core/ui/fade_slide_in.dart';
import '../../../core/ui/nexa_share.dart';
import '../../athlete/domain/arena_review_providers.dart';
import '../../athlete/domain/arena_reputation.dart';
import '../../athlete/domain/favorites_providers.dart';
import '../domain/arena_detail_providers.dart';
import '../domain/arena_list_item.dart';
import '../domain/arena_detail_logic.dart';
import '../domain/arena_detail_profile_logic.dart';
import '../domain/arena_booking_cancellation_policy.dart';
import '../domain/arenas_providers.dart';
import '../../athlete/domain/arena_review.dart';
import '../domain/nearby_arenas_logic.dart';
import 'arena_booking_navigation.dart';
import '../domain/arena_detail_hours_logic.dart';
import '../domain/arena_detail_offers_logic.dart';
import '../domain/slots_page_logic.dart';
import '../../organizer_public_profile/domain/organizer_event.dart';
import 'widgets/arena_detail/arena_detail_agenda.dart';
import 'widgets/arena_detail/arena_detail_about_tab.dart';
import 'widgets/arena_detail/arena_detail_compact_header.dart';
import 'widgets/arena_detail/arena_detail_hours.dart';
import 'widgets/arena_detail/arena_detail_bottom_cta.dart';
import 'widgets/arena_detail/arena_detail_courts_section.dart';
import 'widgets/arena_detail/arena_detail_hero.dart';
import 'widgets/arena_detail/arena_detail_info_sections.dart';
import 'widgets/arena_detail/arena_detail_promotions.dart';
import 'widgets/arena_detail/arena_detail_metrics_bar.dart';
import 'widgets/arena_detail/arena_detail_other_offers.dart';
import 'widgets/arena_detail/arena_detail_play_tab.dart';
import 'widgets/arena_detail/arena_detail_reviews_tab.dart';
import 'widgets/arena_detail/arena_detail_tabs.dart';

/// Detalhe da arena (protótipo NexaGO — dark-first).
class ArenaDetailPage extends ConsumerWidget {
  const ArenaDetailPage({
    super.key,
    required this.arenaId,
    this.initialArena,
    this.isBestPrice = false,
  });

  final String arenaId;
  final ArenaListItem? initialArena;
  final bool isBestPrice;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncArena = ref.watch(arenaByIdProvider(arenaId));
    final reputationAsync = ref.watch(arenaReputationProvider(arenaId));
    final todayAsync = ref.watch(arenaDetailTodayCourtsProvider(arenaId));
    final reviewsAsync = ref.watch(arenaReviewsStreamProvider(arenaId));

    return asyncArena.when(
      data: (remote) {
        final arena = remote ?? initialArena;
        if (arena == null) {
          return Scaffold(
            backgroundColor: context.themeColors.canvas,
            body: AppEmptyView(
              icon: Icons.search_off_rounded,
              title: 'Arena não encontrada',
              subtitle:
                  'Este link pode estar desatualizado ou a arena foi removida.',
              actionLabel: 'Voltar',
              onAction: () => context.pop(),
            ),
          );
        }
        // Nenhum card leva ao detalhe de arena pré-cadastrada, mas a rota aceita
        // id por deep link. Sem isso a página abriria com preço, nota e agenda
        // zerados, parecendo arena quebrada.
        if (arena.isUnclaimed) {
          return Scaffold(
            backgroundColor: context.themeColors.canvas,
            body: AppEmptyView(
              icon: Icons.storefront_outlined,
              title: 'Ainda não reserva pela nexaGO',
              subtitle:
                  'Esta arena está na busca para você encontrar e falar com ela, '
                  'mas ainda não aceita reserva pelo app.',
              actionLabel: 'Voltar',
              onAction: () => context.pop(),
            ),
          );
        }
        return FadeSlideIn(
          child: _ArenaDetailBody(
            arena: arena,
            isBestPrice: isBestPrice,
            reputation: reputationAsync.valueOrNull,
            todaySummary: todayAsync.valueOrNull,
            todayLoading: todayAsync.isLoading,
            reviews: reviewsAsync.valueOrNull ?? const [],
            reviewsLoading: reviewsAsync.isLoading,
          ),
        );
      },
      loading: () {
        if (initialArena != null) {
          return FadeSlideIn(
            child: _ArenaDetailBody(
              arena: initialArena!,
              isBestPrice: isBestPrice,
              reputation: reputationAsync.valueOrNull,
              todaySummary: todayAsync.valueOrNull,
              todayLoading: todayAsync.isLoading,
              reviews: reviewsAsync.valueOrNull ?? const [],
              reviewsLoading: reviewsAsync.isLoading,
            ),
          );
        }
        return Scaffold(
          backgroundColor: context.themeColors.canvas,
          body: AppLoadingView(message: 'Carregando detalhes…'),
        );
      },
      error: (e, _) => Scaffold(
        backgroundColor: context.themeColors.canvas,
        body: AppErrorView(
          title: 'Não foi possível carregar',
          message: friendlyErrorMessage(
            e,
            action: 'Não foi possível abrir a arena',
            logReason: 'arena_detail:load',
          ),
          onRetry: () => ref.invalidate(arenaByIdProvider(arenaId)),
        ),
      ),
    );
  }
}

class _ArenaDetailBody extends ConsumerStatefulWidget {
  const _ArenaDetailBody({
    required this.arena,
    required this.isBestPrice,
    required this.reputation,
    required this.todaySummary,
    required this.todayLoading,
    required this.reviews,
    required this.reviewsLoading,
  });

  final ArenaListItem arena;
  final bool isBestPrice;
  final ArenaReputation? reputation;
  final ArenaDetailTodaySummary? todaySummary;
  final bool todayLoading;
  final List<ArenaReview> reviews;
  final bool reviewsLoading;

  @override
  ConsumerState<_ArenaDetailBody> createState() => _ArenaDetailBodyState();
}

class _ArenaDetailBodyState extends ConsumerState<_ArenaDetailBody>
    with SingleTickerProviderStateMixin {
  bool? _favoriteOverride;
  bool _favoritePending = false;

  /// Dia e horário escolhidos na agenda (a barra de baixo segue isso).
  ArenaDetailAgendaReport? _agenda;

  static const double _heroHeight = 260;

  final ScrollController _scroll = ScrollController();
  late final TabController _tabs = TabController(
    length: ArenaDetailTab.values.length,
    vsync: this,
  );

  /// Nome, local e números do topo: quando somem, o nome vai para a barra.
  final GlobalKey _introKey = GlobalKey();
  final GlobalKey _clubKey = GlobalKey();
  final GlobalKey _plansKey = GlobalKey();
  final GlobalKey _classesKey = GlobalKey();

  /// O nome do topo saiu da tela: a barra compacta mostra nome e status.
  bool _showCompactTitle = false;

  static final _kmFormat = NumberFormat.decimalPattern('pt_BR');

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    _tabs.dispose();
    super.dispose();
  }

  double get _topInset => MediaQuery.paddingOf(context).top;

  /// Altura grudada no alto quando as abas fixam: barra compacta + abas.
  double get _pinnedHeight =>
      _topInset +
      ArenaDetailCompactBar.height +
      ArenaDetailTabBarDelegate.height;

  void _onScroll() {
    final box = _introKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached) return;
    final bottom = box.localToGlobal(Offset.zero).dy + box.size.height;
    // Com as abas grudadas, o fim do topo encosta exatamente na barra:
    // `<=` (com folga de arredondamento) conta esse caso como "saiu".
    final show = bottom <= _topInset + ArenaDetailCompactBar.height + 0.5;
    if (show != _showCompactTitle) setState(() => _showCompactTitle = show);
  }

  /// Deslocamento em que as abas grudam embaixo da barra compacta.
  double? _tabsPinOffset() {
    final box = _introKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    final heroTravel = _heroHeight - (_topInset + ArenaDetailCompactBar.height);
    return heroTravel + box.size.height;
  }

  /// Troca de aba começando do topo dela, com as abas grudadas. Já grudadas,
  /// pula direto; ainda no topo, sobe até grudar (menos em Reservar, que é a
  /// aba de abertura com a foto). [then] roda com a aba nova já na tela.
  void _selectTab(int index, {VoidCallback? then}) {
    if (_tabs.index != index) _tabs.animateTo(index);
    // Rolado fundo numa aba longa, a aba nova pode ser curta: volta ao grude
    // antes de montá-la, para não sobrar um frame em branco.
    final pinNow = _tabsPinOffset();
    if (pinNow != null && _scroll.hasClients && _scroll.offset > pinNow) {
      _scroll.jumpTo(pinNow);
    }
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final pin = _tabsPinOffset();
      if (pin != null) {
        final target = pin.clamp(0.0, _scroll.position.maxScrollExtent);
        if (_scroll.offset >= pin) {
          _scroll.jumpTo(target);
        } else if (index != ArenaDetailTab.book.index) {
          _scroll.animateTo(
            target,
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
          );
        }
      }
      then?.call();
    });
  }

  /// Rola até a seção [key], logo abaixo das abas grudadas.
  void _scrollTo(GlobalKey key) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final box = key.currentContext?.findRenderObject();
      if (!mounted || box is! RenderBox || !box.attached) return;
      if (!_scroll.hasClients) return;
      final dy = box.localToGlobal(Offset.zero).dy;
      final target = _scroll.offset + dy - (_pinnedHeight + 8);
      _scroll.animateTo(
        target.clamp(0.0, _scroll.position.maxScrollExtent),
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _onAgendaReport(ArenaDetailAgendaReport report) {
    setState(() => _agenda = report);
  }

  /// "Outras formas de jogar" (aba Reservar) leva à seção na aba Jogar.
  void _openOffer(ArenaOfferKind kind) {
    final key = switch (kind) {
      ArenaOfferKind.schedulePlan => _plansKey,
      ArenaOfferKind.club => _clubKey,
      ArenaOfferKind.classes => _classesKey,
    };
    _selectTab(ArenaDetailTab.play.index, then: () => _scrollTo(key));
  }

  /// Abre a grade no dia que o atleta está olhando na agenda (hoje, antes de
  /// ele mexer).
  void _openSlots({String? courtId, String? sport}) {
    final now = DateTime.now();
    final day = _agenda?.day ?? DateTime(now.year, now.month, now.day);
    openArenaBookingSlots(
      context,
      arena: widget.arena,
      date: day,
      courtId: courtId,
      sport: sport,
    );
  }

  String _locationLine() {
    final arena = widget.arena;
    final city = arena.city?.trim() ?? '';
    final state = arena.state?.trim() ?? '';
    String base;
    if (city.isNotEmpty && state.isNotEmpty) {
      base = '$city, $state';
    } else if (city.isNotEmpty) {
      base = city;
    } else {
      base = arena.locationLabel;
    }

    final location = ref.watch(userLocationProvider).valueOrNull;
    final km = location != null ? kmFromUserToArena(arena, location) : null;
    if (km != null) {
      final kmLabel = _kmFormat.format(km);
      return '$base · $kmLabel km';
    }
    return base;
  }

  Future<void> _toggleFavorite() async {
    final userId = ref.read(authProvider).valueOrNull?.uid;
    if (userId == null || userId.isEmpty) {
      showAppSnackBar(context, 'Faça login para favoritar arenas.',
          isError: true);
      return;
    }
    if (_favoritePending) return;

    final favoriteIds =
        ref.read(favoriteArenaIdsProvider).valueOrNull ?? const <String>[];
    final isFavorite =
        _favoriteOverride ?? favoriteIds.contains(widget.arena.id);
    final next = !isFavorite;

    setState(() {
      _favoriteOverride = next;
      _favoritePending = true;
    });

    try {
      await ref.read(favoritesServiceProvider).toggleFavoriteArena(
            userId: userId,
            arenaId: widget.arena.id,
            isFavorite: isFavorite,
          );
      if (!mounted) return;
      setState(() {
        _favoritePending = false;
        _favoriteOverride = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _favoritePending = false;
        _favoriteOverride = null;
      });
      showAppSnackBar(
        context,
        'Não foi possível atualizar seus favoritos agora.',
        isError: true,
      );
    }
  }

  Future<void> _share() async {
    final arena = widget.arena;
    final url = AppShareLinks.arenaBooking(arena.id);
    try {
      await nexaShareText(
        context,
        arenaShareMessage(arena, url: url),
        subject: arena.name,
      );
    } on Exception {
      if (!mounted) return;
      showAppSnackBar(
        context,
        'Não foi possível abrir o compartilhar agora.',
        isError: true,
      );
    }
  }

  /// Abre [url] fora do app; avisa com [failureMessage] se nada abrir.
  Future<void> _openExternal(String url, String failureMessage) async {
    final uri = Uri.parse(url);
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Exception {
      opened = false;
    }
    if (!opened && mounted) {
      showAppSnackBar(context, failureMessage, isError: true);
    }
  }

  void _openEvent(OrganizerEvent event) {
    context.pushNamed(
      AppRouteNames.tournamentDetail,
      pathParameters: {'tournamentId': event.id},
    );
  }

  void _openReviews(ArenaListItem arena) {
    final city = arena.city?.trim() ?? '';
    context.pushNamed(
      AppRouteNames.arenaReviews,
      pathParameters: {'arenaId': arena.id},
      queryParameters: {
        'arenaName': arena.name,
        if (city.isNotEmpty) 'arenaCity': city,
      },
    );
  }

  List<ArenaDetailRule> _rules(ArenaListItem arena) {
    final policy = arena.athleteCancelPolicy;
    final payment = arenaPaymentMethodsLabel(
      online: arena.onlinePaymentEnabled,
      onsite: arena.onsitePaymentEnabled,
    );
    return [
      ArenaDetailRule(
        icon: Icons.event_busy_outlined,
        title: ArenaBookingCancellationPolicy.cancellationTitle(policy),
        subtitle: ArenaBookingCancellationPolicy.cancellationSubtitle(
          arena.name,
          policy,
        ),
      ),
      if (payment != null)
        ArenaDetailRule(
          icon: Icons.payments_outlined,
          title: 'Formas de pagamento',
          subtitle: payment,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final arena = widget.arena;
    final reputation = widget.reputation;
    final today = widget.todaySummary;
    final reviews = widget.reviews;

    final favoriteIds =
        ref.watch(favoriteArenaIdsProvider).valueOrNull ?? const <String>[];
    final isFavorite = _favoriteOverride ?? favoriteIds.contains(arena.id);

    final rating = reputation?.ratingAverage ?? arena.ratingAverage;
    final reviewsCount = reputation?.reviewsCount ?? arena.reviewsCount;
    final totalCourts = today?.totalActiveCourts ?? 0;
    final freeCourts = today?.freeCourtsToday ?? 0;
    final entryPrice = arenaEntryPricePerHour(
      courts: [
        for (final summary in today?.courts ?? const <ArenaCourtDaySummary>[])
          summary.court,
      ],
      arenaFallbackPerHour: arena.pricePerHourReais,
    );
    final whatsAppUrl = arenaPartnerWhatsAppUrl(arena);

    final now = DateTime.now();
    final hasOffers =
        ref.watch(arenaDetailOtherOffersProvider(arena.id)).isNotEmpty;
    final hours = ref.watch(arenaDetailHoursProvider(
      (arenaId: arena.id, today: slotDayOnly(now)),
    ));
    final openStatus = hours == null ? null : arenaOpenStatus(hours.today, now);
    final tab = ArenaDetailTab.values[_tabs.index];
    const side = ArenaDetailTabLayout.side;

    final hero = ArenaDetailHero(
      arenaId: arena.id,
      photos: arenaGalleryUrls(arena),
      onShare: _share,
      isBestPrice: widget.isBestPrice,
      isFavorite: isFavorite,
      isFavoritePending: _favoritePending,
      onBack: () => context.pop(),
      onToggleFavorite: _toggleFavorite,
      height: _heroHeight,
    );
    final compactBar = ArenaDetailCompactBar(
      name: arena.name,
      openStatus: openStatus,
      showTitle: _showCompactTitle,
      onBack: () => context.pop(),
      isFavorite: isFavorite,
      isFavoritePending: _favoritePending,
      onToggleFavorite: _toggleFavorite,
    );

    final intro = Padding(
      padding: const EdgeInsets.fromLTRB(side, 16, side, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            arena.name,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w900,
              color: context.themeColors.onSurface,
              letterSpacing: -0.5,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.place_outlined,
                size: 18,
                color: context.themeColors.onSurfaceMuted,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _locationLine(),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: context.themeColors.onSurfaceMuted,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
          if (openStatus != null) ...[
            const SizedBox(height: 6),
            ArenaDetailOpenStatusLine(status: openStatus),
          ],
          const SizedBox(height: 16),
          ArenaDetailMetricsBar(
            rating: rating,
            reviewsCount: reviewsCount,
            entryPricePerHour: entryPrice,
            totalCourts: totalCourts,
            freeCourtsToday: freeCourts,
          ),
          ArenaDetailPromotions(
            arenaId: arena.id,
            onOpenSlots: _openSlots,
          ),
        ],
      ),
    );

    final bookTab = Padding(
      padding: const EdgeInsets.only(
        top: 12,
        bottom: ArenaDetailTabLayout.bottomGap,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ArenaDetailAgenda(arena: arena, onReport: _onAgendaReport),
          Padding(
            padding: EdgeInsets.only(top: hasOffers ? 28 : 0),
            child: ArenaDetailOtherOffers(
              arenaId: arena.id,
              onTap: _openOffer,
            ),
          ),
          const SizedBox(height: 28),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: side),
            child: ArenaDetailCourtsSection(
              arena: arena,
              today: today,
              loading: widget.todayLoading,
              onOpenCourt: (courtId) => _openSlots(courtId: courtId),
              onOpenSport: (sport) => _openSlots(sport: sport),
            ),
          ),
        ],
      ),
    );

    final playTab = ArenaDetailPlayTab(
      arenaId: arena.id,
      arenaName: arena.name,
      arenaLogoUrl: arena.logoUrl,
      now: now,
      onOpenEvent: _openEvent,
      clubKey: _clubKey,
      classesKey: _classesKey,
      plansKey: _plansKey,
    );

    final aboutTab = ArenaDetailAboutTab(
      amenities: arena.amenities,
      weekHours: hours?.week ?? const [],
      todayWeekday: now.weekday,
      address: arenaFullAddress(arena),
      rules: _rules(arena),
      onDirections: arenaHasDirections(arena)
          ? () => _openExternal(
                arenaDirectionsUrl(arena),
                'Não foi possível abrir o mapa.',
              )
          : null,
      onWhatsApp: whatsAppUrl == null
          ? null
          : () => _openExternal(
                whatsAppUrl,
                'Não foi possível abrir o WhatsApp.',
              ),
    );

    final reviewsTab = ArenaDetailReviewsTab(
      arenaId: arena.id,
      reviews: reviews,
      reputation: reputation,
      loading: widget.reviewsLoading,
      now: now,
      onViewAll: () => _openReviews(arena),
    );

    // As quatro abas ficam montadas (a agenda guarda o dia e o horário
    // escolhidos); só a ativa aparece e ocupa espaço.
    Widget tabBody(ArenaDetailTab t, Widget child) => Visibility(
          visible: tab == t,
          maintainState: true,
          child: child,
        );

    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      body: Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => CustomScrollView(
                controller: _scroll,
                physics: const BouncingScrollPhysics(),
                slivers: [
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: ArenaDetailCollapsingHeaderDelegate(
                      hero: hero,
                      heroHeight: _heroHeight,
                      compactBar: compactBar,
                      topInset: _topInset,
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: KeyedSubtree(key: _introKey, child: intro),
                  ),
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: ArenaDetailTabBarDelegate(
                      controller: _tabs,
                      onTap: _selectTab,
                    ),
                  ),
                  SliverToBoxAdapter(
                    // Toda aba ocupa ao menos a tela abaixo das abas: trocar
                    // de aba com elas grudadas não faz o topo pular.
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: (constraints.maxHeight - _pinnedHeight)
                            .clamp(0.0, double.infinity),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          tabBody(ArenaDetailTab.book, bookTab),
                          tabBody(ArenaDetailTab.play, playTab),
                          tabBody(ArenaDetailTab.about, aboutTab),
                          tabBody(ArenaDetailTab.reviews, reviewsTab),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          ArenaDetailBottomCta(
            onPressed: () => _openSlots(),
            entryPricePerHour: entryPrice,
            freeSlotsToday: today?.totalFreeSlotsToday,
            selection: _agenda?.selection,
          ),
        ],
      ),
    );
  }
}
