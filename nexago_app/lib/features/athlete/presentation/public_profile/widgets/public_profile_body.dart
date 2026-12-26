import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/system_ui_overlay_style.dart';
import '../../../../tournaments/presentation/widgets/groups_deck/groups_deck_atoms.dart'
    show GroupsDeckTextScale;
import '../../../../tournaments/presentation/widgets/tournament_podium/podium_stage_gestures.dart';
import 'profile_photo_viewer.dart';
import 'public_profile_dock.dart';
import 'public_profile_dock_buttons.dart';
import 'public_profile_glass.dart';
import 'public_profile_identity.dart';
import 'public_profile_metrics.dart';
import 'public_profile_palette.dart';
import 'public_profile_professor_widgets.dart';
import 'public_profile_sheet_controller.dart';
import 'public_profile_sheet_head.dart';
import 'public_profile_stage.dart';
import 'public_profile_tab_bar.dart';
import 'public_profile_tab_deck.dart';

/// Quem está olhando decide a ação da doca.
enum PublicProfileViewer { visitor, owner, professor }

/// O perfil público montado: a capa parada no fundo, a folha que sobe por cima
/// dela, os botões do alto e a doca presos.
///
/// Guarda só a aba, a folha e se está atualizando; os dados vêm prontos.
class PublicProfileBody extends StatefulWidget {
  const PublicProfileBody({
    super.key,
    required this.identity,
    required this.viewer,
    required this.tabs,
    required this.tabBuilder,
    required this.isFollowing,
    required this.isFollowLoading,
    required this.onFollow,
    required this.onEdit,
    required this.onShare,
    required this.onBack,
    required this.onRefresh,
  });

  final PublicProfileIdentity identity;
  final PublicProfileViewer viewer;

  /// As abas que existem, na ordem. A primeira é a Visão geral.
  final List<PublicProfileTab> tabs;
  final Widget Function(PublicProfileTab tab) tabBuilder;

  final bool isFollowing;
  final bool isFollowLoading;
  final VoidCallback onFollow;
  final VoidCallback onEdit;
  final VoidCallback onShare;
  final VoidCallback onBack;
  final Future<void> Function() onRefresh;

  @override
  State<PublicProfileBody> createState() => _PublicProfileBodyState();
}

class _PublicProfileBodyState extends State<PublicProfileBody> {
  /// Quanto puxar além do repouso para atualizar.
  static const double _refreshPull = 50;

  /// Fonte do sistema até aqui; além disso as linhas perdem o desenho.
  static const double _maxTextScale = 1.3;

  static const double _barMargin = AppSpacing.md;
  static const double _barGap = 6;

  final _sheet = PublicProfileSheetController();

  PublicProfileTab _tab = PublicProfileTab.overview;
  bool _isRefreshing = false;

  /// O dedo está na tela: soltar além de [_refreshPull] atualiza.
  bool _isDragging = false;

  bool get _canShare => widget.viewer != PublicProfileViewer.professor;

  /// Quem já segue ganha a tela inteira para ler; a ação vai para a barra.
  bool get _tucksDock =>
      widget.viewer == PublicProfileViewer.visitor && widget.isFollowing;

  @override
  void didUpdateWidget(PublicProfileBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A aba some se as peladas somem: volta ao início.
    if (!widget.tabs.contains(_tab)) _tab = PublicProfileTab.overview;
  }

  @override
  void dispose() {
    _sheet.dispose();
    super.dispose();
  }

  void _select(PublicProfileTab tab) {
    if (tab != _tab) setState(() => _tab = tab);
    _sheet.showContentStart();
  }

  /// Deslize lateral sobre as abas: 1 = próxima, -1 = anterior.
  void _step(int direction) {
    final next = widget.tabs.indexOf(_tab) + direction;
    if (next < 0 || next >= widget.tabs.length) return;
    _select(widget.tabs[next]);
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;
    switch (notification) {
      case ScrollStartNotification(:final dragDetails):
        _isDragging = dragDetails != null;
      case ScrollUpdateNotification(:final dragDetails):
        if (_isDragging && dragDetails == null) _onRelease();
      case ScrollEndNotification():
        if (_isDragging) _onRelease();
    }
    return false;
  }

  void _onRelease() {
    _isDragging = false;
    if (_sheet.pull >= _refreshPull) unawaited(_refresh());
  }

  Future<void> _refresh() async {
    if (_isRefreshing) return;
    setState(() => _isRefreshing = true);
    unawaited(HapticFeedback.lightImpact());
    try {
      await widget.onRefresh();
    } catch (_) {
      // Quem falhou mostra o próprio erro na tela.
    } finally {
      if (mounted) setState(() => _isRefreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    _sheet.reduceMotion = MediaQuery.disableAnimationsOf(context);
    // O alto da tela é sempre a capa, escura: hora e bateria em branco.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemUiOverlayForBrightness(Brightness.dark).copyWith(
        systemNavigationBarIconBrightness:
            Theme.of(context).brightness == Brightness.dark
                ? Brightness.light
                : Brightness.dark,
      ),
      // Desenhado e aprovado nos tamanhos finais: fora da redução de 90%.
      child: GroupsDeckTextScale(
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: _maxTextScale,
          child: ColoredBox(
            color: PublicProfileStageColors.ground,
            child: LayoutBuilder(builder: _layout),
          ),
        ),
      ),
    );
  }

  Widget _layout(BuildContext context, BoxConstraints constraints) {
    final insets = MediaQuery.viewPaddingOf(context);
    final metrics = PublicProfileMetrics(
      width: constraints.maxWidth,
      height: constraints.maxHeight,
      safeTop: insets.top,
      safeBottom: insets.bottom,
      textScale: MediaQuery.textScalerOf(context).scale(10) / 10,
    );
    _sheet.updateRange(metrics.range);

    const contentHead = PublicProfileMetrics.headHeight;
    return Stack(
      children: [
        Positioned.fill(
          child: PodiumStageGestures(
            controller: _sheet.scroll,
            onSwipe: (_) {},
            child: _stage(metrics),
          ),
        ),
        _followSheet(
          top: metrics.restTop,
          height: metrics.height,
          child: const IgnorePointer(child: PublicProfileSheetGround()),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: metrics.expandedTop + contentHead,
          bottom: 0,
          child: _content(metrics),
        ),
        _followSheet(
          top: metrics.restTop - PublicProfileSheetHead.handleReach,
          height: contentHead + PublicProfileSheetHead.handleReach,
          child: NexaContentWidth(
            child: PublicProfileSheetHead(
              sheet: _sheet,
              onSwipe: _step,
              tabBar: PublicProfileTabBar(
                selected: _tab,
                onChanged: _select,
                showPeladas: widget.tabs.contains(PublicProfileTab.peladas),
                showTournaments:
                    widget.tabs.contains(PublicProfileTab.tournaments),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: metrics.expandedTop + contentHead,
          height: PublicProfileContentShade.height,
          child: PublicProfileContentShade(sheet: _sheet),
        ),
        Positioned(
          left: _barMargin,
          top: metrics.barTop,
          child: PublicProfileGlassButton(
            icon: Icons.arrow_back_ios_new_rounded,
            tooltip: 'Voltar',
            onTap: widget.onBack,
          ),
        ),
        if (_canShare)
          Positioned(
            right: _barMargin,
            top: metrics.barTop,
            child: PublicProfileGlassButton(
              icon: Icons.ios_share_rounded,
              tooltip: 'Compartilhar',
              onTap: widget.onShare,
            ),
          ),
        if (_tucksDock)
          Positioned(
            right: _barMargin + PublicProfileMetrics.barHeight + _barGap,
            top: metrics.barTop,
            child: ValueListenableBuilder(
              valueListenable: _sheet.raised,
              builder: (_, raised, _) => PublicProfileFollowingChip(
                visible: raised,
                isLoading: widget.isFollowLoading,
                onTap: widget.onFollow,
              ),
            ),
          ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: ValueListenableBuilder(
            valueListenable: _sheet.raised,
            builder: (_, raised, child) => PublicProfileDock(
              metrics: metrics,
              tucked: raised && _tucksDock,
              child: child!,
            ),
            child: _dockAction(),
          ),
        ),
      ],
    );
  }

  Widget _dockAction() => switch (widget.viewer) {
        PublicProfileViewer.visitor => PublicProfileFollowButton(
            isFollowing: widget.isFollowing,
            isLoading: widget.isFollowLoading,
            onTap: widget.onFollow,
          ),
        PublicProfileViewer.owner => PublicProfileEditButton(
            onTap: widget.onEdit,
          ),
        PublicProfileViewer.professor => const PublicProfileProfessorBanner(),
      };

  Widget _stage(PublicProfileMetrics metrics) {
    final cover = widget.identity.coverPhotoUrl;
    return PublicProfileStage(
      identity: widget.identity,
      metrics: metrics,
      sheet: _sheet,
      isRefreshing: _isRefreshing,
      barReserve: _barMargin +
          (_canShare ? PublicProfileMetrics.barHeight + _barGap : 0) +
          (_tucksDock ? PublicProfileFollowingChip.width + _barGap : 0),
      onOpenCover: cover == null
          ? null
          : () => openProfilePhotoViewer(context, photoUrls: [cover]),
      onOpenAvatar: () => openProfilePhotoViewer(
        context,
        photoUrls: widget.identity.avatarGallery,
      ),
    );
  }

  /// Preso à folha: sobe e desce com ela, sem refazer o [child].
  Widget _followSheet({
    required double top,
    required double height,
    required Widget child,
  }) =>
      Positioned(
        left: 0,
        right: 0,
        top: top,
        height: height,
        child: AnimatedBuilder(
          animation: _sheet.scroll,
          builder: (_, child) => Transform.translate(
            offset: Offset(0, -_sheet.lift),
            child: child,
          ),
          child: RepaintBoundary(child: child),
        ),
      );

  /// A rolagem única. Começa por um vão do tamanho do curso da folha: é ele
  /// que, rolando, traz a folha para cima.
  Widget _content(PublicProfileMetrics metrics) => ScrollConfiguration(
        // O esticão do Android deformaria a lista e não a folha.
        behavior: ScrollConfiguration.of(context)
            .copyWith(overscroll: false, scrollbars: false),
        child: NotificationListener<ScrollNotification>(
          onNotification: _onScroll,
          child: SingleChildScrollView(
            controller: _sheet.scroll,
            physics: _sheet.physics,
            // O vão deixa passar o toque para a capa, que está embaixo dele.
            hitTestBehavior: HitTestBehavior.deferToChild,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: metrics.range),
                ConstrainedBox(
                  // Com pouco conteúdo a folha ainda precisa chegar ao alto.
                  constraints: BoxConstraints(minHeight: metrics.contentHeight),
                  child: PublicProfileTabDeck(
                    tabs: widget.tabs,
                    selected: _tab,
                    onSelect: _select,
                    child: NexaContentWidth(
                      child: Padding(
                        padding: EdgeInsets.only(bottom: metrics.contentFoot),
                        child: widget.tabBuilder(_tab),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}
