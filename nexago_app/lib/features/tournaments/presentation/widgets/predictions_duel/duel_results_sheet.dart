import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/predictions/duel/prediction_duel_view.dart';
import '../predictions_ranking/ranking_body_parts.dart';
import '../predictions_ranking/ranking_palette.dart';
import 'duel_results_body.dart';
import 'duel_results_geometry.dart';
import 'duel_results_header.dart';
import 'duel_results_peek.dart';
import 'duel_results_surface.dart';

/// A folha "Resultados", presa ao pé da seção: fechada mostra o resumo,
/// puxada para cima cobre o palco até [topInset].
///
/// Ocupa a seção inteira e se desenha no pé. Uma rolagem só sobe a folha e
/// depois corre a lista: o dedo não precisa soltar no meio. Acima da folha
/// nada é tocável, e o toque chega ao palco.
class DuelResultsSheet extends StatefulWidget {
  const DuelResultsSheet({
    super.key,
    required this.results,
    required this.topInset,
    required this.bottomInset,
    required this.onOpenRanking,
    required this.onChangePick,
    this.startExpanded = false,
  });

  /// Altura da folha fechada, fora [bottomInset]: o palco termina acima dela.
  static double peekHeight(BuildContext context) =>
      DuelResultsMetrics.headerHeight(context) +
      DuelResultsMetrics.peekBodyHeight(context);

  final PredictionDuelResults results;

  /// Até onde a folha sobe: o pé da barra do topo.
  final double topInset;

  /// Área segura de baixo ou, no Modo Focus, a folga da barra de vidro.
  final double bottomInset;
  final VoidCallback onOpenRanking;

  /// "Trocar" num palpite que vai começar: a folha fecha e o palco vai ao jogo.
  final ValueChanged<String> onChangePick;

  /// Sem jogo no palco, a folha já abre em cima.
  final bool startExpanded;

  @override
  State<DuelResultsSheet> createState() => _DuelResultsSheetState();
}

class _DuelResultsSheetState extends State<DuelResultsSheet> {
  static const _slideDuration = Duration(milliseconds: 320);
  static const _slideCurve = Cubic(0.2, 0.8, 0.2, 1);
  static const double _tailGap = 24;

  /// O conteúdo aparece e o resumo some logo no começo da subida.
  static const double _bodyFadeRate = 2.4;
  static const double _peekFadeRate = 5;
  static const int _fadeSteps = 20;

  /// Nasce na primeira montagem, quando já se sabe onde é "aberta".
  ScrollController? _controller;
  ScrollController get _scroll => _controller!;

  late final DuelResultsPhysics _physics = DuelResultsPhysics(
    geometry: () => _geometry,
    startedAtTop: () => _settledAtTop,
    reduceMotion: () => _reduceMotion,
  );

  DuelResultsGeometry _geometry = const DuelResultsGeometry(
    height: 0,
    topInset: 0,
    peek: 0,
  );
  bool _reduceMotion = false;

  /// Passou da metade: a seta vira, o conteúdo aceita toque e o voltar fecha.
  late bool _raised = widget.startExpanded;
  late bool _settledAtTop = widget.startExpanded;
  double _knownOffset = 0;

  double get _offset {
    final scroll = _scroll;
    return scroll.hasClients && scroll.position.hasPixels
        ? scroll.offset
        : scroll.initialScrollOffset;
  }

  double get _progress => _geometry.progressAt(_offset);

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _onScroll() {
    final offset = _knownOffset = _offset;
    if (_geometry.isAtTop(offset)) {
      _settledAtTop = true;
    } else if (_geometry.isAtRest(offset)) {
      _settledAtTop = false;
    }
    final raised = _progress > 0.5;
    if (raised != _raised) setState(() => _raised = raised);
  }

  /// O layout pode corrigir a rolagem sem avisar o controlador (lista que
  /// encolheu): redesenha tudo no lugar certo.
  bool _onMetrics(ScrollMetricsNotification notification) {
    if (notification.depth == 0 &&
        notification.metrics.pixels != _knownOffset) {
      setState(() => _knownOffset = notification.metrics.pixels);
    }
    return false;
  }

  /// Aparelho que girou, barra que mudou: a folha aberta continua aberta.
  void _adopt(DuelResultsGeometry geometry) {
    final before = _geometry;
    _geometry = geometry;
    final controller = _controller;
    if (controller == null) {
      _controller = ScrollController(
        initialScrollOffset: widget.startExpanded ? geometry.range : 0,
        keepScrollOffset: false,
      )..addListener(_onScroll);
      _knownOffset = _controller!.initialScrollOffset;
      return;
    }
    final shift = geometry.range - before.range;
    if (shift == 0 || !_raised || !controller.hasClients) return;
    controller.position.correctBy(shift);
    _knownOffset = _offset;
  }

  Future<void> _slideTo(double target) async {
    if (!_scroll.hasClients) return;
    if (_reduceMotion) {
      _scroll.jumpTo(target);
      return;
    }
    await _scroll.animateTo(
      target,
      duration: _slideDuration,
      curve: _slideCurve,
    );
  }

  void _open() => unawaited(_slideTo(_geometry.range));
  void _close() => unawaited(_slideTo(0));
  void _toggle() => _raised ? _close() : _open();

  void _changePick(String matchId) {
    _close();
    widget.onChangePick(matchId);
  }

  @override
  Widget build(BuildContext context) {
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    // Aberta por falta de jogo no palco, a folha é a própria tela: voltar sai.
    // Montada fora da vista (Ranking em cena, outra aba do Focus), o voltar não
    // é dela.
    final closesOnBack =
        _raised && !widget.startExpanded && Visibility.of(context);
    return PopScope(
      canPop: !closesOnBack,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && closesOnBack) _close();
      },
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: DuelResultsMetrics.maxTextScale,
        child: LayoutBuilder(
          builder: (context, constraints) {
            _adopt(
              DuelResultsGeometry(
                height: constraints.maxHeight,
                topInset: widget.topInset,
                peek: DuelResultsSheet.peekHeight(context) + widget.bottomInset,
              ),
            );
            // Aberta, o palco sai da leitura de tela.
            return BlockSemantics(blocking: _raised, child: _surface(context));
          },
        ),
      ),
    );
  }

  Widget _surface(BuildContext context) => CustomPaint(
    painter: DuelResultsBackdrop(
      scroll: _scroll,
      offset: () => _offset,
      geometry: _geometry,
    ),
    child: ClipRRect(
      clipper: DuelResultsClipper(
        scroll: _scroll,
        top: () => _geometry.sheetTopAt(_offset),
      ),
      // Fechada, a folha inteira abre com um toque.
      child: GestureDetector(
        onTap: _raised ? null : _open,
        excludeFromSemantics: true,
        child: ColoredBox(
          color: RankingPalette.sheet,
          child: Stack(
            fit: StackFit.expand,
            children: [
              NotificationListener<ScrollMetricsNotification>(
                onNotification: _onMetrics,
                child: _content(context),
              ),
              _peek(context),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _content(BuildContext context) => CustomScrollView(
    // O esticão do Android descolaria a folha do pé.
    scrollBehavior: ScrollConfiguration.of(
      context,
    ).copyWith(overscroll: false, scrollbars: false),
    controller: _scroll,
    physics: _physics,
    slivers: [
      SliverPersistentHeader(
        pinned: true,
        delegate: _PinnedBox(
          maxExtent: _geometry.restTop,
          minExtent: _geometry.topInset,
          child: const SizedBox.expand(),
        ),
      ),
      _header(context),
      _body(),
      _tail(),
    ],
  );

  Widget _header(BuildContext context) {
    final height = DuelResultsMetrics.headerHeight(context);
    return SliverPersistentHeader(
      pinned: true,
      delegate: _PinnedBox(
        maxExtent: height,
        minExtent: height,
        child: DuelResultsHeader(
          results: widget.results,
          raised: _raised,
          onToggle: _toggle,
          onOpenRanking: widget.onOpenRanking,
        ),
      ),
    );
  }

  Widget _body() {
    final body = SliverIgnorePointer(
      ignoring: !_raised,
      sliver: DuelResultsBody(
        results: widget.results,
        onChangePick: _changePick,
      ),
    );
    return RankingScrollSelector<double>(
      listenable: _scroll,
      selector: () => _fade(_progress * _bodyFadeRate),
      builder: (_, opacity) => SliverOpacity(opacity: opacity, sliver: body),
    );
  }

  /// Folga de baixo. Com pouco conteúdo cresce: a folha precisa de rolagem
  /// bastante para chegar ao alto.
  Widget _tail() => SliverLayoutBuilder(
    builder: (_, constraints) => SliverToBoxAdapter(
      child: SizedBox(
        height: math.max(
          widget.bottomInset + _tailGap,
          constraints.viewportMainAxisExtent +
              _geometry.range -
              constraints.precedingScrollExtent,
        ),
      ),
    ),
  );

  Widget _peek(BuildContext context) {
    final peek = SizedBox(
      height: DuelResultsMetrics.peekBodyHeight(context),
      child: DuelResultsPeek(results: widget.results, onOpen: _open),
    );
    final header = DuelResultsMetrics.headerHeight(context);
    return AnimatedBuilder(
      animation: _scroll,
      child: peek,
      builder: (_, child) => Positioned(
        left: 0,
        right: 0,
        top: _geometry.sheetTopAt(_offset) + header,
        child: Opacity(
          opacity: _fade(1 - _progress * _peekFadeRate),
          child: child,
        ),
      ),
    );
  }

  /// Em degraus finos: não refaz a árvore a cada quadro.
  static double _fade(double value) =>
      (value.clamp(0.0, 1.0) * _fadeSteps).round() / _fadeSteps;
}

class _PinnedBox extends SliverPersistentHeaderDelegate {
  const _PinnedBox({
    required this.maxExtent,
    required this.minExtent,
    required this.child,
  });

  @override
  final double maxExtent;
  @override
  final double minExtent;
  final Widget child;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) =>
      SizedBox.expand(child: child);

  @override
  bool shouldRebuild(_PinnedBox old) =>
      old.maxExtent != maxExtent ||
      old.minExtent != minExtent ||
      old.child != child;
}
