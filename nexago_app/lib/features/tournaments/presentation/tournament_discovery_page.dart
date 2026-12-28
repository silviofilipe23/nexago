import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/auth/active_role_providers.dart';
import 'package:nexago_app/core/auth/app_mobile_role.dart';
import 'package:nexago_app/core/layout/nexa_content_width.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/features/arena/domain/arena_access_provider.dart';
import 'package:nexago_app/features/athlete/domain/athlete_shell_providers.dart';
import 'package:nexago_app/features/athlete/domain/tournament_access_providers.dart';
import 'package:nexago_app/features/tournaments/domain/hub_mosaic/hub_mosaic_extras.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/compete_hub/compete_hub_search_sheet.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/groups_deck/groups_deck_atoms.dart'
    show GroupsDeckTextScale;
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_access_banner.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_body.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_dock.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_dock_clearance.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_header.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';

/// As peças têm altura fixa: a fonte do sistema cresce dentro delas até aqui.
const double _maxTextScale = 1.3;

/// Aba Hub do atleta, em mosaico: cada destino é uma peça com o dado vivo da
/// pessoa, com atalhos no toque longo. As seis principais cabem na primeira
/// tela; os extras ficam abaixo, a um toque do "Mais N" da doca. O conteúdo em
/// destaque (carrossel de competições, convites) mora na Início.
class TournamentDiscoveryPage extends ConsumerStatefulWidget {
  const TournamentDiscoveryPage({super.key});

  @override
  ConsumerState<TournamentDiscoveryPage> createState() =>
      _TournamentDiscoveryPageState();
}

class _TournamentDiscoveryPageState
    extends ConsumerState<TournamentDiscoveryPage> {
  final GlobalKey _extrasKey = GlobalKey();
  final ValueNotifier<double> _offset = ValueNotifier(0);
  final ValueNotifier<HubMosaicDockJump> _jump =
      ValueNotifier(HubMosaicDockJump.more);

  /// Rolagem a partir da qual o "Mais N" vira "Topo".
  static const double _farOffset = 60;

  @override
  void dispose() {
    _offset.dispose();
    _jump.dispose();
    super.dispose();
  }

  /// Só a lista da página: a faixa de torneios também rola, dentro da peça.
  void _track(ScrollMetrics metrics) {
    // O fim de uma rolagem pode chegar no meio do layout, quando não se pode
    // reconstruir nada: fica para depois do quadro.
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      scheduler.addPostFrameCallback((_) {
        if (mounted) _apply(metrics);
      });
      return;
    }
    _apply(metrics);
  }

  void _apply(ScrollMetrics metrics) {
    _offset.value = metrics.pixels;
    final reach = metrics.maxScrollExtent;
    // Lista curta não chega aos 60: a metade do que ela rola já conta.
    final far = metrics.pixels > math.min(_farOffset, reach / 2);
    _jump.value = reach < 1
        ? HubMosaicDockJump.none
        : far
            ? HubMosaicDockJump.top
            : HubMosaicDockJump.more;
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth == 0) _track(notification.metrics);
    return false;
  }

  bool _onMetrics(ScrollMetricsNotification notification) {
    if (notification.depth == 0) _track(notification.metrics);
    return false;
  }

  void _scrollToExtras() {
    final target = _extrasKey.currentContext;
    final box = target?.findRenderObject();
    if (target == null || box == null) return;
    final position = Scrollable.of(target).position;
    final revealed =
        RenderAbstractViewport.of(box).getOffsetToReveal(box, 0).offset;
    final header =
        MediaQuery.paddingOf(context).top + HubMosaicHeaderMetrics.barHeight;
    _scrollTo(position, revealed - header);
  }

  void _scrollToTop() {
    final target = _extrasKey.currentContext;
    if (target != null) _scrollTo(Scrollable.of(target).position, 0);
  }

  void _scrollTo(ScrollPosition position, double offset) {
    final target =
        offset.clamp(position.minScrollExtent, position.maxScrollExtent);
    if (MediaQuery.disableAnimationsOf(context)) {
      position.jumpTo(target);
      return;
    }
    position.animateTo(
      target,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: context.themeColors.canvas,
      // Desenhado e aprovado nos tamanhos finais: fora da redução de 90%.
      child: GroupsDeckTextScale(
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: _maxTextScale,
          child: HubMosaicDockClearance(
            builder: (context, clearance) => LayoutBuilder(
              builder: (context, constraints) => _layout(
                context,
                height: constraints.maxHeight,
                inset: NexaContentWidth.insetFor(constraints.maxWidth),
                clearance: clearance,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _layout(
    BuildContext context, {
    required double height,
    required double inset,
    required double clearance,
  }) {
    final extras = ref.watch(hubMosaicVisibleExtrasProvider);
    return Stack(
      fit: StackFit.expand,
      children: [
        _scrollView(
          context,
          extras: extras,
          height: height,
          inset: inset,
          clearance: clearance,
        ),
        Align(
          alignment: Alignment.topCenter,
          child: HubMosaicHeaderBar(
            offset: _offset,
            sideInset: inset,
            onOpenArenaPanel: _showsArenaPanel()
                ? () => context.push(AppRoutes.arenaDashboard)
                : null,
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: ValueListenableBuilder<HubMosaicDockJump>(
            valueListenable: _jump,
            builder: (context, jump, _) => HubMosaicDock(
              barClearance: clearance,
              sideInset: inset,
              extras: extras,
              jump: extras.isEmpty && jump == HubMosaicDockJump.more
                  ? HubMosaicDockJump.none
                  : jump,
              onSearch: () => showCompeteHubSearchSheet(context),
              onMore: _scrollToExtras,
              onTop: _scrollToTop,
            ),
          ),
        ),
      ],
    );
  }

  bool _showsArenaPanel() {
    final allowed = ref.watch(arenaPanelAccessProvider).valueOrNull ?? false;
    final role = ref.watch(activeMobileRoleProvider);
    return allowed && role == AppMobileRole.arena;
  }

  Widget _scrollView(
    BuildContext context, {
    required List<HubMosaicExtra> extras,
    required double height,
    required double inset,
    required double clearance,
  }) {
    final access = ref.watch(tournamentAccessStateProvider);
    final safeTop = MediaQuery.paddingOf(context).top;
    final dockFromBottom = HubMosaicDock.topFromBottom(clearance);
    final density = hubMosaicDensityFor(
      contentTop: safeTop + HubMosaicHeaderMetrics.contentTop,
      dockTop: height - dockFromBottom,
      showsAccessBanner: HubMosaicAccessBanner.shouldShow(access),
    );
    final side = HubMosaicMetrics.screenH + inset;

    return NotificationListener<ScrollMetricsNotification>(
      onNotification: _onMetrics,
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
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
                side,
                0,
                side,
                HubMosaicDock.scrollPadding(clearance),
              ),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const HubMosaicLargeTitle(),
                    HubMosaicBody(
                      density: density,
                      access: access,
                      extras: extras,
                      extrasKey: _extrasKey,
                      coveredInsets: EdgeInsets.only(
                        top: safeTop + HubMosaicHeaderMetrics.barHeight,
                        bottom: dockFromBottom + HubMosaicDock.fadeHeight / 2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
