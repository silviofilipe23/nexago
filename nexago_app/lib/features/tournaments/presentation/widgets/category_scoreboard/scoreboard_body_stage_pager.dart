import 'dart:async';

import 'package:flutter/widgets.dart';

import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';

/// Qual página do palco está acesa, amarrada à partida e não à posição: o
/// placar ao vivo troca a lista de páginas a toda hora.
class ScoreboardStagePager {
  ScoreboardStagePager(List<ScoreboardStagePage> pages) : _pages = pages {
    controller.addListener(_readPage);
  }

  static const _slideDuration = Duration(milliseconds: 340);
  static const _slideCurve = Curves.easeOutCubic;

  final controller = PageController();

  /// Índice da página acesa.
  final current = ValueNotifier<int>(0);

  bool reduceMotion = false;

  List<ScoreboardStagePage> _pages;

  /// Partida pedida ao palco que ainda não veio numa página.
  String? _awaited;

  /// Partida fixada que está saindo: some quando o deslize acaba.
  String? _leavingId;
  bool _isDisposed = false;

  ScoreboardStagePage get currentPage => _pages[current.value];

  void dispose() {
    _isDisposed = true;
    controller.dispose();
    current.dispose();
  }

  void _readPage() {
    final page = controller.hasClients ? controller.page : null;
    if (page != null) _light(page.round());
  }

  void _light(int index) => current.value = index.clamp(0, _pages.length - 1);

  /// Dados novos: fica na página da mesma partida; se ela saiu, na mais
  /// próxima.
  void updatePages(List<ScoreboardStagePage> pages) {
    final shownId = currentPage.matchId;
    final shownIndex = current.value;
    _pages = pages;
    final kept = pages.indexWhere((page) => page.matchId == shownId);
    final next = kept >= 0 ? kept : shownIndex.clamp(0, pages.length - 1);
    if (next != shownIndex) {
      if (controller.hasClients) controller.jumpToPage(next);
      _light(next);
    }
    _showAwaited();
  }

  void _showAwaited() {
    final id = _awaited;
    if (id == null || !_pages.any((page) => page.matchId == id)) return;
    _awaited = null;
    // A página nova só existe para o `PageView` depois do layout.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_isDisposed) show(id);
    });
  }

  /// Desliza até a partida. Falso quando ela não está no palco: aí espera por
  /// ela nos próximos dados.
  bool show(String matchId) {
    // Mudou de ideia: a que estava saindo fica.
    if (matchId == _leavingId) _leavingId = null;
    final index = _pages.indexWhere((page) => page.matchId == matchId);
    _awaited = index < 0 ? matchId : null;
    if (index < 0) return false;
    unawaited(_slideTo(index));
    return true;
  }

  /// Passa a página, em ciclo. Na fixada, volta à primeira e então chama
  /// [onLeavePinned], se no caminho o atleta não pôs outra partida no palco.
  Future<void> next({required VoidCallback onLeavePinned}) async {
    if (_leavingId != null) return;
    _awaited = null;
    final page = currentPage;
    if (!page.isPinned) {
      return _slideTo((current.value + 1) % _pages.length);
    }
    _leavingId = page.matchId;
    await _slideTo(0);
    final isStillLeaving = _leavingId == page.matchId;
    _leavingId = null;
    if (_isDisposed || !isStillLeaving || _awaited != null) return;
    final isStillPinned = _pages.any(
      (other) => other.isPinned && other.matchId == page.matchId,
    );
    if (isStillPinned) onLeavePinned();
  }

  Future<void> _slideTo(int index) async {
    if (!controller.hasClients) {
      _light(index);
      return;
    }
    if (reduceMotion) {
      controller.jumpToPage(index);
      return;
    }
    await controller.animateToPage(
      index,
      duration: _slideDuration,
      curve: _slideCurve,
    );
  }
}
