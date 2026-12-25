import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../domain/predictions/ranking/prediction_ranking_view.dart';
import '../tournament_podium/podium_stage_gestures.dart';
import 'ranking_body_geometry.dart';
import 'ranking_body_notch.dart';
import 'ranking_body_parts.dart';
import 'ranking_body_physics.dart';
import 'ranking_body_scroll.dart';
import 'ranking_dock.dart';
import 'ranking_metrics.dart';
import 'ranking_palette.dart';
import 'ranking_rows.dart';
import 'ranking_stage.dart';

/// O Ranking montado: palco preso no alto, folha rolando por baixo e a doca.
///
/// Guarda só a rolagem e o clarão da linha; para onde cada toque leva é
/// decisão de quem o monta.
class RankingBody extends StatefulWidget {
  const RankingBody({
    super.key,
    required this.view,
    required this.topInset,
    required this.bottomInset,
    required this.onAction,
    required this.onOpenPerson,
    required this.onOpenRules,
    this.busy = false,
    this.fadeTop = false,
  });

  final PredictionRankingView view;

  /// Do alto do corpo até a base da barra do topo.
  final double topInset;

  /// Área segura de baixo, ou a folga da navegação do Focus.
  final double bottomInset;
  final ValueChanged<PredictionRankingActionKind> onAction;
  final ValueChanged<String> onOpenPerson;
  final VoidCallback onOpenRules;
  final bool busy;

  /// O alto do palco nasce suave: no Focus a foto continua acima do corpo, e o
  /// véu do palco faria um degrau ali.
  final bool fadeTop;

  @override
  State<RankingBody> createState() => _RankingBodyState();
}

class _RankingBodyState extends State<RankingBody> {
  static const _slideDuration = Duration(milliseconds: 360);
  static const _slideCurve = Curves.easeOutCubic;

  /// Parte do respiro antes de "Quem já está dentro" que fica sob a faixa.
  static const double _lineupLead = 46;
  static const double _maxTextScale = 1.3;

  /// Mais que o clarão da linha: depois disso ela pode sair e voltar à tela
  /// sem piscar de novo.
  static const _flashHold = Duration(milliseconds: 1400);

  final _scroll = ScrollController();
  final _lineupListKey = GlobalKey();

  late final RankingSheetPhysics _physics = RankingSheetPhysics(
    geometry: () => _geometry,
    reduceMotion: () => _reduceMotion,
  );

  /// Medidas da última montagem: a física e os gestos leem daqui.
  RankingBodyGeometry _geometry = const RankingBodyGeometry(
    height: 0,
    topInset: 0,
    bottomInset: 0,
    lineup: false,
  );
  bool _reduceMotion = false;

  String? _flashUserId;
  Timer? _flashTimer;

  /// Última rolagem que o palco, o cabeçalho e a doca já conhecem.
  double _knownOffset = 0;

  double get _offset =>
      _scroll.hasClients && _scroll.position.hasPixels ? _scroll.offset : 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_rememberOffset);
  }

  void _rememberOffset() => _knownOffset = _offset;

  @override
  void dispose() {
    _flashTimer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _slideTo(double target) async {
    if (!_scroll.hasClients) return;
    final end = target.clamp(0.0, _scroll.position.maxScrollExtent);
    if (_reduceMotion) {
      _scroll.jumpTo(end);
      return;
    }
    await _scroll.animateTo(end, duration: _slideDuration, curve: _slideCurve);
  }

  void _toggleSheet() =>
      unawaited(_slideTo(_geometry.isRaisedAt(_offset) ? 0 : _geometry.range));

  /// Leva à linha de quem olha e a faz piscar; no pódio, volta ao palco.
  Future<void> _goToViewer() async {
    final index = widget.view.viewer.rowIndex;
    final rows = widget.view.rows;
    if (index == null || index >= rows.length) return _slideTo(0);

    final userId = rows[index].person.userId;
    _setFlash(null);
    await _slideTo(_geometry.offsetToRow(rows, index));
    // A linha só pisca na passagem de nulo para o id: um quadro entre os dois.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    _setFlash(userId);
    _flashTimer = Timer(_flashHold, () => _setFlash(null));
  }

  void _setFlash(String? userId) {
    _flashTimer?.cancel();
    if (_flashUserId != userId) setState(() => _flashUserId = userId);
  }

  /// "12 atletas já estão dentro": a lista sobe até a base da faixa.
  void _showLineup() {
    final list = _lineupListKey.currentContext?.findRenderObject();
    if (list is! RenderSliver) return;
    unawaited(
      _slideTo(
        list.constraints.precedingScrollExtent -
            _geometry.pinnedTop +
            _lineupLead,
      ),
    );
  }

  VoidCallback? get _onCapsuleTap =>
      widget.view.viewer.standing == PredictionViewerStanding.ranked
      ? () => unawaited(_goToViewer())
      : null;

  bool _isCapsuleVisible() {
    final index = widget.view.viewer.rowIndex;
    final rows = widget.view.rows;
    if (index == null || index >= rows.length) return true;
    return !_geometry.isRowSeen(rows, index, _offset);
  }

  /// O layout corrige a rolagem sem avisar o controlador (lista que encolheu,
  /// aparelho que girou): redesenha tudo no lugar certo.
  bool _onMetrics(ScrollMetricsNotification notification) {
    if (notification.metrics.pixels != _knownOffset) setState(() {});
    return false;
  }

  @override
  Widget build(BuildContext context) {
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: _maxTextScale,
      child: LayoutBuilder(
        builder: (context, constraints) {
          _rememberOffset();
          _geometry = RankingBodyGeometry(
            height: constraints.maxHeight,
            topInset: widget.topInset,
            bottomInset: widget.bottomInset,
            lineup: widget.view.phase == PredictionRankingPhase.lineup,
            firstRowExtent: switch (widget.view.rows) {
              [final first, ...] => RankingRowsSliver.extentOf(first),
              _ => 0,
            },
          );
          return Stack(
            fit: StackFit.expand,
            children: [
              RankingReadingOrder(2, child: _sheet()),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: RankingReadingOrder(1, child: _stage()),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: RankingReadingOrder(3, child: _dock()),
              ),
            ],
          );
        },
      ),
    );
  }

  /// A folha tem fundo próprio até embaixo: com lista curta a foto da tela não
  /// pode aparecer.
  Widget _sheet() => ClipRRect(
    clipper: RankingSheetClipper(
      scroll: _scroll,
      top: () => _geometry.sheetTopAt(_offset),
    ),
    child: ColoredBox(
      color: RankingPalette.sheet,
      child: NotificationListener<ScrollMetricsNotification>(
        onNotification: _onMetrics,
        child: _sheetScroll(),
      ),
    ),
  );

  Widget _sheetScroll() => RankingBodyScroll(
    view: widget.view,
    geometry: _geometry,
    controller: _scroll,
    physics: _physics,
    isRaised: () => _geometry.isRaisedAt(_offset),
    lineupListKey: _lineupListKey,
    flashUserId: _flashUserId,
    onToggle: _toggleSheet,
    onOpenRules: widget.onOpenRules,
    onOpenPerson: widget.onOpenPerson,
  );

  /// Com a folha presa o palco não muda: rolar a lista não o refaz.
  Widget _stage() => RankingScrollSelector<double>(
    listenable: _scroll,
    selector: () => _geometry.stageOffsetAt(_offset),
    builder: (_, offset) {
      return SizedBox(
        height: _geometry.sheetTopAt(offset) + RankingMetrics.sheetCorner,
        child: ClipPath(
          clipper: const RankingSheetNotchClipper(),
          child: PodiumStageGestures(
            controller: _scroll,
            // Aqui não há categoria para trocar de lado.
            onSwipe: (_) {},
            child: RankingTopFade(
              enabled: widget.fadeTop,
              child: RankingStage(
                view: widget.view,
                collapse: _geometry.collapseAt(offset),
                topInset: widget.topInset,
                onOpenPerson: widget.onOpenPerson,
                onShowLineup: _geometry.lineup ? _showLineup : null,
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _dock() => RankingScrollSelector<bool>(
    listenable: _scroll,
    selector: _isCapsuleVisible,
    builder: (_, visible) => RankingDock(
      viewer: widget.view.viewer,
      action: widget.view.action,
      capsuleVisible: visible,
      bottomInset: widget.bottomInset,
      onAction: () => widget.onAction(widget.view.action.kind),
      onCapsuleTap: _onCapsuleTap,
      busy: widget.busy,
    ),
  );
}
