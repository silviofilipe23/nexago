import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_body_sheet_physics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_metrics.dart';

/// Onde a folha está e para onde ela vai: a rolagem única da tela e os três
/// encaixes de [ScoreboardMetrics].
///
/// Avisa quem a ouve só quando a folha se mexe: rolar a lista acima do encaixe
/// alto não muda nada no palco nem na cabeça, e não os reconstrói.
class ScoreboardSheetController extends ChangeNotifier {
  ScoreboardSheetController(this._metrics)
    : scroll = ScrollController(
        initialScrollOffset: _metrics.initialOffset,
        keepScrollOffset: false,
      ),
      _restOffset = _metrics.initialOffset,
      _announcedOffset = _metrics.initialOffset {
    scroll.addListener(announceMove);
  }

  static const _slideDuration = Duration(milliseconds: 340);
  static const _slideCurve = Curves.easeOutCubic;

  /// Diferença que o olho não vê: já está no encaixe.
  static const _snapTolerance = 1.0;

  final ScrollController scroll;
  late final physics = ScoreboardSheetPhysics(releaseTarget: _releaseTarget);

  /// "Reduzir movimento": a folha muda de encaixe sem animar.
  bool reduceMotion = false;

  ScoreboardMetrics _metrics;

  /// Último encaixe em que a folha parou, ou para onde foi mandada.
  double _restOffset;

  /// Posição da folha na última vez em que os ouvintes foram avisados.
  double _announcedOffset;

  /// Para onde a rolagem já está indo sozinha. A lista muda de altura no meio
  /// do voo e o `Scrollable` pergunta de novo: a resposta tem de ser a mesma.
  double? _flightTarget;

  /// Quanto da lista estava rolado acima do encaixe alto.
  double _listDepth = 0;
  int _pointers = 0;
  bool _isDisposed = false;

  ScoreboardMetrics get metrics => _metrics;

  bool get _hasPixels => scroll.hasClients && scroll.position.hasPixels;

  double get offset => _hasPixels ? scroll.offset : _metrics.initialOffset;

  /// Onde a folha está: a rolagem sem a parte que é só da lista. Negativa no
  /// elástico do iOS.
  double get sheetOffset => math.min(offset, _metrics.highOffset);

  /// A rolagem do jeito que o palco lê: sem a lista e sem o elástico.
  double get stageOffset => offset.clamp(0.0, _metrics.highOffset);

  bool get isHigh => offset >= _metrics.highOffset - _snapTolerance;

  bool get isShowingBigScore =>
      _metrics.hasBigScore && offset < _metrics.midOffset / 2;

  @override
  void dispose() {
    _isDisposed = true;
    scroll.dispose();
    super.dispose();
  }

  /// Avisa os ouvintes se a folha saiu de onde estava.
  void announceMove() {
    final current = sheetOffset;
    if (current == _announcedOffset) return;
    _announcedOffset = current;
    notifyListeners();
  }

  /// Medidas novas (o bloco laranja saiu, o aparelho girou): a folha continua
  /// no encaixe em que estava e a lista na altura em que era lida; se havia um
  /// voo, ele termina no mesmo encaixe. Chamado antes do layout, por quem já
  /// está reconstruindo a tela: não avisa os ouvintes.
  void updateMetrics(ScoreboardMetrics next) {
    final previous = _metrics;
    if (previous == next) return;
    _metrics = next;
    _restOffset = _translate(_restOffset, previous, next);
    final flight = _flightTarget;
    final target = flight == null ? null : _translate(flight, previous, next);
    _flightTarget = target;
    if (!_hasPixels) return;
    scroll.position.correctPixels(
      _translate(scroll.position.pixels, previous, next),
    );
    _announcedOffset = sheetOffset;
    if (target != null) {
      _afterFrame(() => _resumeFlight(target));
    } else {
      _keepListPosition(scroll.position);
    }
  }

  void _resumeFlight(double target) {
    // Um toque no meio do caminho já deu outro destino à folha.
    if (_flightTarget == target) slideTo(target);
  }

  /// A inércia solta na lista recomeça sozinha da posição corrigida quando o
  /// conteúdo muda de tamanho. Se não mudou, ela voltaria à posição antiga no
  /// quadro seguinte. Nesse caso, a lista para onde está.
  void _keepListPosition(ScrollPosition position) {
    final corrected = position.pixels;
    final oldExtent = position.maxScrollExtent;
    _afterFrame(() {
      final isCoasting =
          _hasPixels && scroll.position.isScrollingNotifier.value;
      if (isCoasting &&
          _pointers == 0 &&
          (scroll.position.maxScrollExtent - oldExtent).abs() <
              _snapTolerance) {
        scroll.jumpTo(corrected);
      }
      settle();
    });
  }

  static double _translate(
    double offset,
    ScoreboardMetrics from,
    ScoreboardMetrics to,
  ) {
    // Deitado não há palco: ao desvirar, a tela volta a como abre, a não ser
    // que a lista já estivesse rolada.
    if (!from.hasStage && to.hasStage && offset < _snapTolerance) {
      return to.midOffset;
    }
    if (offset >= from.highOffset) {
      return to.highOffset + offset - from.highOffset;
    }
    if (offset >= from.midOffset) {
      return to.midOffset +
          from.midToHigh(offset) * (to.highOffset - to.midOffset);
    }
    return math.min(offset, 0) + from.bigToMid(offset) * to.midOffset;
  }

  void slideTo(double target) {
    _restOffset = math.min(target, _metrics.highOffset);
    _flightTarget = null;
    if (!_hasPixels) return;
    final position = scroll.position;
    final reachable = target.clamp(0.0, position.maxScrollExtent);
    if ((reachable - position.pixels).abs() < _snapTolerance) return;
    if (reduceMotion) {
      scroll.jumpTo(reachable);
      return;
    }
    _flightTarget = reachable;
    unawaited(
      scroll.animateTo(reachable, duration: _slideDuration, curve: _slideCurve),
    );
  }

  void slideToMid() => slideTo(_metrics.midOffset);

  /// Só desce: quem está no meio ou embaixo continua onde está. Sem palco não
  /// há para onde descer, e a lista não sai do lugar.
  void lowerToMid() {
    if (_metrics.hasStage && offset > _metrics.midOffset) slideToMid();
  }

  /// Lista nova: sobe para o começo dela.
  void raiseToListStart() {
    _listDepth = 0;
    slideTo(_metrics.highOffset);
  }

  /// Toque na cabeça: do alto desce ao meio, senão sobe para onde a lista
  /// estava.
  void toggle() {
    if (!_metrics.hasStage) return;
    if (!isHigh) {
      slideTo(_metrics.highOffset + _listDepth);
      return;
    }
    _rememberList();
    slideToMid();
  }

  /// Botão do palco: placar grande ou de volta ao meio.
  void toggleZoom() {
    if (!_metrics.hasStage) return;
    isShowingBigScore ? slideToMid() : slideTo(_metrics.snapOffsets.first);
  }

  void onPointerDown() {
    _pointers++;
    _flightTarget = null;
  }

  void onPointerUp() {
    _pointers = math.max(0, _pointers - 1);
    if (_pointers == 0) _afterFrame(settle);
  }

  /// A rolagem parou. Num encaixe ou na lista, guarda; no meio do caminho
  /// (movimento reduzido, roda do mouse), assenta.
  void onScrollEnd() {
    _flightTarget = null;
    if (isHigh) {
      _restOffset = _metrics.highOffset;
      _rememberList();
      return;
    }
    if (_isAtSnap(offset)) {
      _restOffset = offset;
      return;
    }
    _afterFrame(settle);
  }

  void settle() {
    if (!_hasPixels || _pointers > 0) return;
    if (scroll.position.isScrollingNotifier.value) return;
    if (_isAtSnap(offset)) return;
    final target = _metrics.settleTarget(
      offset: offset,
      restOffset: _restOffset,
    );
    if (target != null) slideTo(target);
  }

  double? _releaseTarget(double pixels, double projected) {
    final flight = _flightTarget;
    if (flight != null) return flight;
    final high = _metrics.highOffset;
    final inList = pixels >= high - _snapTolerance;
    if (inList && projected >= high - _snapTolerance) return null;
    // Sem animar: para aqui, e o fim da rolagem assenta de um salto.
    if (reduceMotion) return pixels;
    // Da lista, o embalo para no começo dela em vez de derrubar a folha.
    final target = inList ? high : _snapFor(projected);
    if ((target - pixels).abs() >= _snapTolerance) _flightTarget = target;
    return target;
  }

  double _snapFor(double projected) =>
      _metrics.settleTarget(
        offset: math.max(0, projected),
        restOffset: _restOffset,
      ) ??
      _metrics.highOffset;

  bool _isAtSnap(double offset) =>
      isHigh ||
      _metrics.snapOffsets.any(
        (snap) => (snap - offset).abs() < _snapTolerance,
      );

  void _rememberList() =>
      _listDepth = math.max(0, offset - _metrics.highOffset);

  void _afterFrame(VoidCallback action) {
    final binding = WidgetsBinding.instance;
    binding.addPostFrameCallback((_) {
      if (!_isDisposed) action();
    });
    binding.ensureVisualUpdate();
  }
}
