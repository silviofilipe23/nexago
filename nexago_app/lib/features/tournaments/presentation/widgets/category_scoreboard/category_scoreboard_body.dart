import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import 'package:nexago_app/core/layout/nexa_breakpoints.dart';
import 'package:nexago_app/core/layout/nexa_content_width.dart';
import 'package:nexago_app/core/theme/system_ui_overlay_style.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_body_drag.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_body_sheet_controller.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_body_stage_pager.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_dock.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_sheet_ground.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_sheet_head.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_sheet_scroll_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_top_bar.dart';

/// A visão Partidas da categoria (visual Placar) montada: palco preso no alto,
/// folha que sobe por cima dele e a doca do polegar.
///
/// Guarda só a rolagem, a página do palco e a doca aberta ou fechada. Filtro e
/// partida fixada são de quem a usa, e voltam por [view].
class CategoryScoreboardBody extends StatefulWidget {
  const CategoryScoreboardBody({
    super.key,
    required this.view,
    required this.categoryName,
    required this.categoryMeta,
    required this.tabs,
    required this.onBack,
    required this.onOpenMatch,
    required this.onToggleFollow,
    required this.onSelectFilter,
    required this.onPinMatch,
    required this.onUnpinMatch,
  });

  final CategoryScoreboardView view;
  final String categoryName;

  /// "Dupla · Iniciante · 8 duplas".
  final String categoryMeta;
  final List<ScoreboardDockTab> tabs;
  final VoidCallback onBack;

  /// Id da partida, nos quatro.
  final ValueChanged<String> onOpenMatch;
  final ValueChanged<String> onToggleFollow;

  /// Pôr no palco uma partida que não está lá.
  final ValueChanged<String> onPinMatch;

  /// Id do filtro.
  final ValueChanged<String> onSelectFilter;

  /// Tirar do palco a fixada.
  final VoidCallback onUnpinMatch;

  @override
  State<CategoryScoreboardBody> createState() => _CategoryScoreboardBodyState();
}

class _CategoryScoreboardBodyState extends State<CategoryScoreboardBody> {
  /// Até onde da subida da folha a página de ouro ainda está por trás da barra
  /// do topo.
  static const _goldUntil = 0.45;

  late final _pager = ScoreboardStagePager(widget.view.stagePages);
  final _dockKey = GlobalKey<ScoreboardDockState>();

  /// Nasce no primeiro layout: a rolagem inicial depende do tamanho da tela.
  ScoreboardSheetController? _sheetOrNull;

  @override
  void didUpdateWidget(CategoryScoreboardBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.view, widget.view)) {
      _pager.updatePages(widget.view.stagePages);
    }
  }

  @override
  void dispose() {
    _pager.dispose();
    _sheetOrNull?.dispose();
    super.dispose();
  }

  ScoreboardSheetController _sheetFor(ScoreboardMetrics metrics) =>
      (_sheetOrNull ??= ScoreboardSheetController(metrics))
        ..updateMetrics(metrics)
        ..reduceMotion = MediaQuery.disableAnimationsOf(context);

  ScoreboardMetrics _metricsIn(BoxConstraints constraints) =>
      ScoreboardMetrics.resolve(
        size: Size(
          constraints.maxWidth.clamp(0, NexaBreakpoints.readableContentWidth),
          constraints.maxHeight,
        ),
        padding: MediaQuery.viewPaddingOf(context),
        peek: widget.view.peek,
      );

  void _putOnStage(String matchId) {
    _dockKey.currentState?.closeFilters();
    if (!_pager.show(matchId)) widget.onPinMatch(matchId);
    _sheetOrNull?.lowerToMid();
  }

  void _openRow(ScoreboardRow row) => row.opensDetail
      ? widget.onOpenMatch(row.matchId)
      : _putOnStage(row.matchId);

  void _nextPage() =>
      unawaited(_pager.next(onLeavePinned: () => widget.onUnpinMatch()));

  void _selectFilter(String id) {
    widget.onSelectFilter(id);
    _sheetOrNull?.raiseToListStart();
  }

  /// Tocar na visão em que já se está traz a folha de volta ao meio.
  List<ScoreboardDockTab> get _tabs => [
    for (final tab in widget.tabs)
      if (tab.isSelected)
        ScoreboardDockTab(
          label: tab.label,
          isSelected: true,
          onTap: () {
            tab.onTap();
            _sheetOrNull?.slideToMid();
          },
        )
      else
        tab,
  ];

  bool _onScrollEnd(ScrollEndNotification notification) {
    // Os cartões do dia também rolam, por dentro: não são a folha.
    if (notification.depth == 0) _sheetOrNull?.onScrollEnd();
    return false;
  }

  /// O layout corrige a rolagem sem avisar o controlador: põe o palco no lugar
  /// certo.
  bool _onMetrics(ScrollMetricsNotification notification) {
    if (notification.depth == 0) _sheetOrNull?.announceMove();
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final palette = ScoreboardPalette.of(context);
    _pager.reduceMotion = MediaQuery.disableAnimationsOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemUiOverlayForBrightness(Theme.of(context).brightness),
      child: ColoredBox(
        color: palette.ground,
        child: LayoutBuilder(
          builder: (_, constraints) {
            final sheet = _sheetFor(_metricsIn(constraints));
            return Listener(
              onPointerDown: (_) => sheet.onPointerDown(),
              onPointerUp: (_) => sheet.onPointerUp(),
              onPointerCancel: (_) => sheet.onPointerUp(),
              child: Stack(fit: StackFit.expand, children: _layers(sheet)),
            );
          },
        ),
      ),
    );
  }

  /// De baixo para cima. O palco e a cabeça da folha ficam FORA da rolagem,
  /// para responder ao primeiro toque mesmo com a lista deslizando.
  List<Widget> _layers(ScoreboardSheetController sheet) {
    final metrics = sheet.metrics;
    return [
      ScoreboardSheetGround(sheet: sheet),
      _ReadingOrder(3, child: _list(sheet)),
      Positioned(
        top: 0,
        left: 0,
        right: 0,
        child: NexaContentWidth(child: _ReadingOrder(1, child: _stage(sheet))),
      ),
      _head(sheet),
      Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        height: ScoreboardSheetFoot.heightFor(metrics),
        child: NexaContentWidth(
          child: ScoreboardSheetFoot(controller: sheet.scroll),
        ),
      ),
      Positioned(
        top: 0,
        left: 0,
        right: 0,
        child: _ReadingOrder(0, child: _topBar(sheet)),
      ),
      Positioned(
        left: 0,
        right: 0,
        bottom: metrics.dockBottom,
        child: NexaContentWidth(child: _ReadingOrder(4, child: _dock())),
      ),
    ];
  }

  Widget _list(ScoreboardSheetController sheet) =>
      NotificationListener<ScrollMetricsNotification>(
        onNotification: _onMetrics,
        child: NotificationListener<ScrollEndNotification>(
          onNotification: _onScrollEnd,
          child: ScoreboardSheetScrollView(
            controller: sheet.scroll,
            physics: sheet.physics,
            view: widget.view,
            metrics: sheet.metrics,
            endPadding: ScoreboardSheetFoot.listClearance(sheet.metrics),
            onPutOnStage: _putOnStage,
            onOpenRow: _openRow,
            onToggleFollow: widget.onToggleFollow,
          ),
        ),
      );

  Widget _stage(ScoreboardSheetController sheet) => ScoreboardVerticalDrag(
    controller: sheet.scroll,
    // O deslize entre páginas não é rolagem da tela: não sai daqui.
    child: NotificationListener<ScrollNotification>(
      onNotification: (_) => true,
      child: ListenableBuilder(
        listenable: Listenable.merge([sheet, _pager.current]),
        builder: (_, _) {
          return SizedBox(
            // Puxar além do encaixe de baixo (iOS) estica o palco, sem fresta.
            height: sheet.metrics.stageHeight(sheet.sheetOffset),
            child: ScoreboardStage(
              pages: widget.view.stagePages,
              strip: widget.view.strip,
              metrics: sheet.metrics,
              offset: sheet.stageOffset,
              pageController: _pager.controller,
              currentPage: _pager.current.value,
              semanticsLabel: widget.view.stageSemanticsLabel,
              onOpenMatch: widget.onOpenMatch,
              onToggleFollow: widget.onToggleFollow,
              onToggleZoom: sheet.toggleZoom,
              onNextPage: _nextPage,
              onStripTap: _putOnStage,
            ),
          );
        },
      ),
    ),
  );

  Widget _head(ScoreboardSheetController sheet) => ListenableBuilder(
    listenable: sheet,
    builder: (_, _) => Positioned(
      top: sheet.metrics.sheetTop(sheet.sheetOffset),
      left: 0,
      right: 0,
      child: NexaContentWidth(
        child: _ReadingOrder(
          2,
          child: ScoreboardVerticalDrag(
            controller: sheet.scroll,
            child: ScoreboardSheetHead(
              head: widget.view.head,
              isHigh: sheet.isHigh,
              // Deitado a folha não sobe nem desce.
              onTap: sheet.metrics.hasStage ? sheet.toggle : null,
            ),
          ),
        ),
      ),
    ),
  );

  Widget _topBar(ScoreboardSheetController sheet) => ListenableBuilder(
    listenable: Listenable.merge([sheet, _pager.current]),
    builder: (context, _) {
      final isOnGold =
          _pager.currentPage.isGold &&
          sheet.metrics.midToHigh(sheet.stageOffset) < _goldUntil;
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: systemUiOverlayForBrightness(
          isOnGold ? Brightness.light : Theme.of(context).brightness,
        ),
        child: NexaContentWidth(
          child: Padding(
            padding: EdgeInsets.only(top: sheet.metrics.topInset),
            child: ScoreboardTopBar(
              categoryName: widget.categoryName,
              categoryMeta: widget.categoryMeta,
              isOnGold: isOnGold,
              onBack: widget.onBack,
            ),
          ),
        ),
      );
    },
  );

  Widget _dock() => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: ScoreboardMetrics.dockSideMargin,
    ),
    child: ScoreboardDock(
      key: _dockKey,
      tabs: _tabs,
      filterLabel: widget.view.filterButtonLabel,
      isFiltered: widget.view.isFiltered,
      filters: widget.view.filters,
      onSelectFilter: _selectFilter,
    ),
  );
}

/// As camadas se sobrepõem: sem isto o leitor de tela começaria pela lista.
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
