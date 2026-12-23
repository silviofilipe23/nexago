import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/system_ui_overlay_style.dart';
import '../../../domain/focus/campaign_story.dart';
import '../../../domain/podium/tournament_podium_view.dart';
import 'podium_dock.dart';
import 'podium_outsider_strip.dart';
import 'podium_palette.dart';
import 'podium_panel.dart';
import 'podium_scroll_view.dart';
import 'podium_stage.dart';
import 'podium_stage_gestures.dart';
import 'podium_top_bar.dart';

/// A tela de pódio (visual Degraus) montada: palco preso no alto, painel do
/// degrau aceso rolando por baixo e a barra do polegar.
///
/// Guarda só a categoria ativa e o degrau aceso; para onde cada toque leva é
/// decisão da página. Precisa de ao menos uma categoria em [view].
class TournamentPodiumBody extends StatefulWidget {
  const TournamentPodiumBody({
    super.key,
    required this.view,
    required this.onBack,
    required this.onOpenMatch,
    required this.onOpenTeam,
    required this.onOpenAward,
    required this.onOpenBracket,
    required this.onShareCampaign,
  });

  final PodiumScreenView view;
  final VoidCallback onBack;

  /// Id da partida.
  final ValueChanged<String> onOpenMatch;

  /// Id da equipe.
  final ValueChanged<String> onOpenTeam;

  /// Id da categoria, nos dois.
  final ValueChanged<String> onOpenAward;
  final ValueChanged<String> onOpenBracket;
  final ValueChanged<CampaignStoryData> onShareCampaign;

  @override
  State<TournamentPodiumBody> createState() => _TournamentPodiumBodyState();
}

class _TournamentPodiumBodyState extends State<TournamentPodiumBody>
    with SingleTickerProviderStateMixin {
  static const _resizeDuration = Duration(milliseconds: 280);
  static const _resizeCurve = Curves.easeOutCubic;

  final _scroll = ScrollController();

  /// Altura do palco inteiro, sem a área segura. Animada: as categorias têm
  /// palcos de alturas diferentes e o painel não pode pular.
  late final AnimationController _extent = AnimationController.unbounded(
    vsync: this,
    value: PodiumStage.expandedHeightOf(_category),
  );
  late final Listenable _stageChanges = Listenable.merge([_scroll, _extent]);

  /// Fixa desde a primeira montagem: resultado novo em outra categoria não
  /// tira ninguém daqui (ver [_settledIn]).
  late String _shownCategoryId = _initialIn(widget.view).categoryId;

  /// Já escolheu ou rolou: daqui em diante só o toque dele troca a categoria.
  bool _engaged = false;

  /// Nulo até o atleta acender um degrau; até lá vale o inicial da categoria.
  int? _pickedPlace;

  double _heldOffset = 0;

  /// Rolagem com que o palco foi desenhado pela última vez.
  double _paintedOffset = 0;

  PodiumCategoryView get _category => _categoryIn(widget.view);

  int get _place => _placeIn(_category);

  double get _offset =>
      _scroll.hasClients && _scroll.position.hasPixels ? _scroll.offset : 0;

  double get _collapseRange => _extent.value - PodiumStage.collapsedHeight;

  @override
  void didUpdateWidget(TournamentPodiumBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.view, widget.view)) return;
    final before = _categoryIn(oldWidget.view);
    if (_offset > 0) {
      // Já está lendo: dado que chega depois não troca o que ele vê.
      _engaged = true;
      _pickedPlace ??= _placeIn(before);
    }
    final after = _settledIn(widget.view);
    _shownCategoryId = after.categoryId;
    if (after.categoryId != before.categoryId) {
      _pickedPlace = null;
      _settleStage(after);
    } else if (PodiumStage.expandedHeightOf(after) !=
        PodiumStage.expandedHeightOf(before)) {
      _animateExtentTo(PodiumStage.expandedHeightOf(after));
    }
  }

  @override
  void dispose() {
    _extent.dispose();
    _scroll.dispose();
    super.dispose();
  }

  PodiumCategoryView _categoryIn(PodiumScreenView view) =>
      view.categoryById(_shownCategoryId) ?? _initialIn(view);

  PodiumCategoryView _initialIn(PodiumScreenView view) =>
      view.categoryById(view.initialCategoryId) ?? view.categories.first;

  /// Categoria que fica na tela quando chegam dados novos. A única que toma o
  /// lugar da atual é a do atleta, que pode ser reconhecida depois do resto.
  PodiumCategoryView _settledIn(PodiumScreenView view) {
    final current = _categoryIn(view);
    final initial = _initialIn(view);
    final viewerArrived =
        initial.isViewerHighlighted && !current.isViewerHighlighted;
    return !_engaged && viewerArrived ? initial : current;
  }

  int _placeIn(PodiumCategoryView category) {
    for (final place in [_pickedPlace, category.initialPlace]) {
      if (place != null && _canLight(category, place)) return place;
    }
    return 1;
  }

  bool _canLight(PodiumCategoryView category, int place) =>
      place == PodiumPanel.outsiderPlace
      ? category.outsider?.campaign != null
      : category.stepAt(place) != null;

  void _selectCategory(String categoryId) {
    if (categoryId == _category.categoryId) return;
    setState(() {
      _engaged = true;
      _shownCategoryId = categoryId;
      _pickedPlace = null;
    });
    _settleStage(_category);
  }

  void _swipeCategory(int step) {
    final categories = widget.view.categories;
    final next =
        categories.indexWhere((c) => c.categoryId == _category.categoryId) +
        step;
    if (next < 0 || next >= categories.length) return;
    _selectCategory(categories[next].categoryId);
  }

  void _selectPlace(int place) {
    if (place == _place) return;
    setState(() {
      _engaged = true;
      _pickedPlace = place;
      _heldOffset = math.max(0, _offset);
    });
  }

  /// Categoria nova: a rolagem volta ao topo e o palco cresce de onde está.
  void _settleStage(PodiumCategoryView category) {
    final visible = _extent.value - _offset.clamp(0.0, _collapseRange);
    _heldOffset = 0;
    if (_offset != 0) _scroll.jumpTo(0);
    _extent.value = visible;
    _animateExtentTo(PodiumStage.expandedHeightOf(category));
  }

  void _animateExtentTo(double target) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _extent.value = target;
      return;
    }
    _extent.animateTo(target, duration: _resizeDuration, curve: _resizeCurve);
  }

  /// O layout corrige a rolagem sem avisar o controlador (conteúdo que
  /// encolheu, aparelho que girou): redesenha o palco no lugar certo.
  bool _onMetrics(ScrollMetricsNotification notification) {
    if (notification.metrics.axis == Axis.vertical &&
        notification.metrics.pixels != _paintedOffset) {
      setState(() {});
    }
    return false;
  }

  VoidCallback? _primaryAction(PodiumCategoryView category) {
    switch (category.action.kind) {
      case PodiumActionKind.sharePodium:
      case PodiumActionKind.shareCampaign:
        final story = category.viewerStory;
        return story == null ? null : () => widget.onShareCampaign(story);
      case PodiumActionKind.openBracket:
        return () => widget.onOpenBracket(category.categoryId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final view = widget.view;
    final category = _category;
    final colors = context.themeColors;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemUiOverlayForBrightness(
        colors.isDark ? Brightness.dark : Brightness.light,
      ),
      child: ColoredBox(
        color: colors.canvas,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _ReadingOrder(2, child: _content(category)),
            _pinnedToTop(_ReadingOrder(1, child: _stage(category))),
            _pinnedToTop(
              _ReadingOrder(
                0,
                child: PodiumTopBar(
                  categoryName: category.categoryName,
                  tournamentName: view.tournamentName,
                  onBack: widget.onBack,
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _ReadingOrder(
                3,
                child: PodiumDock(
                  categories: view.categories,
                  selectedCategoryId: category.categoryId,
                  onSelectCategory: _selectCategory,
                  action: category.action,
                  onAction: _primaryAction(category),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// No tablet, a coluna de leitura das outras subpáginas do torneio.
  Widget _pinnedToTop(Widget child) => Positioned(
    top: 0,
    left: 0,
    right: 0,
    child: NexaContentWidth(child: child),
  );

  Widget _stage(PodiumCategoryView category) {
    final topInset = MediaQuery.viewPaddingOf(context).top;
    return PodiumStageGestures(
      controller: _scroll,
      onSwipe: _swipeCategory,
      child: ListenableBuilder(
        listenable: _stageChanges,
        builder: (_, __) {
          final offset = _paintedOffset = _offset;
          final range = _collapseRange;
          // Puxar além do topo (iOS) estica o palco: sem fresta até o painel.
          final height = _extent.value - math.min(offset, range);
          return SizedBox(
            height: height + topInset,
            child: PodiumStage(
              key: ValueKey(category.categoryId),
              category: category,
              selectedPlace: _place,
              collapse: range <= 0 ? 0 : (offset / range).clamp(0.0, 1.0),
              onSelectPlace: _selectPlace,
              onOpenFinalist: (finalist) {
                final teamId = finalist.profileTeamId;
                if (teamId != null) widget.onOpenTeam(teamId);
              },
            ),
          );
        },
      ),
    );
  }

  Widget _content(PodiumCategoryView category) {
    final outsider = category.outsider;
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: _onMetrics,
      child: PodiumScrollView(
        controller: _scroll,
        stageExtent: _extent,
        topInset: MediaQuery.viewPaddingOf(context).top,
        dockHeight: PodiumDock.heightOf(
          context,
          hasRail: widget.view.categories.length > 1,
        ),
        heldOffset: _heldOffset,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (outsider != null)
              PodiumOutsiderStrip(
                outsider: outsider,
                selected: _place == PodiumPanel.outsiderPlace,
                onTap: () => _selectPlace(PodiumPanel.outsiderPlace),
              ),
            _panel(category),
          ],
        ),
      ),
    );
  }

  Widget _panel(PodiumCategoryView category) {
    final palette = PodiumPalette.of(context);
    final place = _place;
    final isOutsider = place == PodiumPanel.outsiderPlace;
    final finalScore = category.finalScore;
    final categoryId = category.categoryId;
    return PodiumPanel(
      category: category,
      selectedPlace: place,
      accent: isOutsider ? palette.outsiderFill : palette.litFill(place),
      onAccent: isOutsider ? palette.onOutsiderFill : palette.onLitFill(place),
      onOpenFinal: finalScore == null
          ? null
          : () => widget.onOpenMatch(finalScore.matchId),
      onOpenStage: (stage) {
        final matchId = stage.matchId;
        if (matchId != null) widget.onOpenMatch(matchId);
      },
      onOpenAward: () => widget.onOpenAward(categoryId),
      onOpenTeamProfile: widget.onOpenTeam,
      // O botão laranja já é a chave: não repete o atalho.
      onOpenBracket: category.action.kind == PodiumActionKind.openBracket
          ? null
          : () => widget.onOpenBracket(categoryId),
    );
  }
}

/// As camadas se sobrepõem: sem isto o leitor de tela começaria pelo painel.
class _ReadingOrder extends StatelessWidget {
  const _ReadingOrder(this.order, {required this.child});

  final double order;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    sortKey: OrdinalSortKey(order),
    child: child,
  );
}
