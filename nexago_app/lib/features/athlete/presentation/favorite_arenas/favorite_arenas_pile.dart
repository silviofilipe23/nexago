import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/layout/nexa_content_width.dart';
import '../../domain/favorite_arenas/favorite_arena_card_view.dart';
import '../../domain/favorite_arenas/favorite_arenas_pile_layout.dart';
import 'favorite_arena_card_surface.dart';
import 'favorite_arena_pile_card.dart';
import 'favorite_arenas_empty.dart';
import 'favorite_arenas_header.dart';
import 'favorite_arenas_pile_motion.dart';

/// A carteira de arenas favoritas: cartões sobrepostos, um deles aberto no
/// lugar. Ocupa a tela toda e leva o cabeçalho, que encolhe junto com ela.
///
/// Quem manda em qual está aberto é a página ([openId]); aqui ficam o
/// movimento, o gesto e a rolagem de quando as favoritas não cabem.
class FavoriteArenasPile extends ConsumerStatefulWidget {
  const FavoriteArenasPile({
    super.key,
    required this.cards,
    required this.openId,
    required this.footLift,
    required this.search,
    required this.onOpen,
    required this.onClose,
    required this.onRemove,
    required this.onOpenArena,
    required this.onReserve,
    required this.onSearch,
    required this.onBack,
  });

  final List<FavoriteArenaCardView> cards;
  final String? openId;

  /// Quanto o pé sobe para o aviso de "Desfazer".
  final double footLift;
  final ({String day, String time})? search;
  final ValueChanged<String> onOpen;
  final VoidCallback onClose;
  final ValueChanged<FavoriteArenaCardView> onRemove;
  final ValueChanged<FavoriteArenaCardView> onOpenArena;
  final ValueChanged<FavoriteArenaCardView> onReserve;
  final VoidCallback onSearch;
  final VoidCallback onBack;

  @override
  ConsumerState<FavoriteArenasPile> createState() => _FavoriteArenasPileState();
}

class _FavoriteArenasPileState extends ConsumerState<FavoriteArenasPile>
    with SingleTickerProviderStateMixin {
  static const double _side = 16;

  /// Com a pilha rolando, puxar o conjunto para baixo além do topo fecha.
  static const double _closePull = 56;

  /// Acima disso o cartão perde o desenho; a fonte do sistema para aqui.
  static const double _maxTextScale = 1.6;

  final _motion = FavoritePileMotion();
  final _scroll = ScrollController();
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;

  /// O último retrato de cada cartão, para desenhar o que já saiu da lista e
  /// ainda está deslizando para fora.
  final Map<String, FavoriteArenaCardView> _known = {};

  /// Onde a pilha fechada estava quando um cartão abriu.
  double _closedOffset = 0;
  double _dragDistance = 0;
  double _pull = 0;
  late FavoriteArenaCoverBuilder _coverOf;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _scroll.dispose();
    _motion.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    final delta = elapsed - _lastTick;
    _lastTick = elapsed;
    if (!_motion.tick(delta.inMicroseconds / Duration.microsecondsPerSecond)) {
      _ticker.stop();
    }
  }

  void _wake() {
    if (_ticker.isActive) return;
    _lastTick = Duration.zero;
    _ticker.start();
  }

  // ── Gesto ──

  void _onDragStart(String id) {
    _ticker.stop();
    _dragDistance = 0;
    _motion.dragStart(id);
  }

  void _onDragUpdate(DragUpdateDetails details) {
    _dragDistance += details.delta.dy;
    _motion.dragUpdate(_dragDistance);
  }

  void _onDragEnd(String id, double velocity) {
    if (!_motion.isDragging) return;
    switch (_motion.dragEnd(velocity)) {
      case FavoritePileRelease.open:
        widget.onOpen(id);
      case FavoritePileRelease.close:
        widget.onClose();
      case FavoritePileRelease.settle:
        break;
    }
    _wake();
  }

  void _onDragCancel() {
    if (!_motion.isDragging) return;
    _motion.dragCancel();
    _wake();
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification is ScrollUpdateNotification &&
        notification.dragDetails != null) {
      _pull = -notification.metrics.pixels;
    } else if (notification is ScrollUpdateNotification ||
        notification is ScrollEndNotification) {
      final pulled = _pull;
      _pull = 0;
      if (pulled > _closePull &&
          widget.cards.length > 1 &&
          _motion.layout.openId != null) {
        widget.onClose();
      }
    }
    return false;
  }

  // ── Arrumação ──

  void _arrange(FavoritePileViewport viewport, double width) {
    final before = _motion.layoutOrNull;
    final moving = _motion.update(
      order: [for (final card in widget.cards) card.id],
      openId: widget.openId,
      viewport: viewport,
      exitX: -(width + 72),
      reduceMotion: MediaQuery.disableAnimationsOf(context),
    );
    if (before != null && before.openId != _motion.layout.openId) {
      _moveScroll(viewport, before);
    }
    if (moving) _wake();
  }

  /// Abrir começa do topo e fechar volta para perto de onde se estava. As
  /// poses são deslocadas o mesmo tanto da rolagem: na tela, nenhum pulo.
  void _moveScroll(FavoritePileViewport viewport, FavoritePileLayout before) {
    if (!_scroll.hasClients) return;
    final from = _scroll.offset;
    final layout = _motion.layout;
    final double to;
    if (layout.openId != null) {
      if (before.openId == null) _closedOffset = from;
      to = 0;
    } else {
      to = favoritePileRevealOffset(
        closed: layout,
        id: before.openId,
        viewport: viewport,
        previous: _closedOffset,
      );
    }
    if (to == from) return;
    _pull = 0;
    if (!MediaQuery.disableAnimationsOf(context)) {
      _motion.rebase(
        to - from,
        condense: before.openId == null ? _scrollCondense(viewport) : 0,
      );
    }
    _scroll.jumpTo(to);
  }

  /// O título também encolhe quando a pilha fechada rola.
  double _scrollCondense(FavoritePileViewport viewport) {
    if (!_scroll.hasClients) return 0;
    return (_scroll.offset / (viewport.closedTop - viewport.openTop))
        .clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    _coverOf = ref.watch(favoriteArenaCoverProvider);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: _maxTextScale,
      child: NexaReadableInset(
        builder: (context, inset) => LayoutBuilder(
          builder: (context, constraints) =>
              _build(context, constraints.biggest, inset),
        ),
      ),
    );
  }

  Widget _build(BuildContext context, Size size, double inset) {
    final padding = MediaQuery.viewPaddingOf(context);
    final viewport = FavoritePileViewport(
      height: size.height,
      topInset: padding.top,
      bottomInset: padding.bottom,
      footLift: widget.footLift,
      textGrowth: math.max(1, MediaQuery.textScalerOf(context).scale(20) / 20),
    );
    final width = size.width - 2 * (inset + _side);
    for (final card in widget.cards) {
      _known[card.id] = card;
    }
    _arrange(viewport, width);
    final layout = _motion.layout;

    return Stack(
      children: [
        if (widget.cards.isEmpty)
          Positioned.fill(
            child: FavoriteArenasEmpty(
              viewport: viewport,
              inset: inset,
              onSearch: widget.onSearch,
            ),
          ),
        // Com chave: o vazio entra embaixo sem recriar a pilha, que ainda tem
        // um cartão saindo.
        Positioned.fill(
          key: const ValueKey('pile'),
          child: IgnorePointer(
            ignoring: widget.cards.isEmpty,
            child: NotificationListener<ScrollNotification>(
              onNotification: _onScroll,
              child: SingleChildScrollView(
                key: const Key('favorite-arenas-scroll'),
                controller: _scroll,
                physics: layout.scrolls
                    ? const BouncingScrollPhysics()
                    : const NeverScrollableScrollPhysics(),
                child: SizedBox(
                  height: math.max(size.height, layout.contentHeight),
                  child: AnimatedBuilder(
                    animation: _motion,
                    builder: (context, _) =>
                        _pile(layout, left: inset + _side, width: width),
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          key: const ValueKey('header'),
          left: 0,
          right: 0,
          top: 0,
          child: AnimatedBuilder(
            animation: Listenable.merge([_motion, _scroll]),
            builder: (context, _) => FavoriteArenasHeader(
              onBack: widget.onBack,
              condense: math.max(_motion.condense, _scrollCondense(viewport)),
              count: widget.cards.length,
              search: widget.cards.isEmpty ? null : widget.search,
              inset: inset,
              masks: layout.scrolls,
            ),
          ),
        ),
      ],
    );
  }

  Widget _pile(
    FavoritePileLayout layout, {
    required double left,
    required double width,
  }) {
    final openId = layout.openId;
    final collapses = openId != null && widget.cards.length > 1;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // O fundo, dos lados e entre os cartões, também recolhe.
        if (collapses)
          Positioned.fill(
            child: GestureDetector(
              key: const Key('favorite-arenas-backdrop'),
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: widget.onClose,
            ),
          ),
        if (layout.searchTop case final top?)
          Positioned(
            left: left,
            width: width,
            top: top,
            height: FavoritePileMetrics.searchHeight,
            child: FavoriteArenasSearchSlot(onTap: widget.onSearch),
          ),
        for (final card in widget.cards)
          _positioned(card, layout, left: left, width: width),
        if (collapses)
          Positioned(
            left: left + width / 2 - 22,
            top: layout.poses[openId]!.y - 12,
            width: 44,
            height: 44,
            child: _draggable(
              openId,
              enabled: !layout.scrolls,
              child: Semantics(
                key: const Key('favorite-arenas-collapse'),
                container: true,
                button: true,
                label: 'Recolher',
                onTap: widget.onClose,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTap: widget.onClose,
                ),
              ),
            ),
          ),
        for (final id in _motion.leaving)
          if (_known[id] case final card?)
            _positioned(card, layout, left: left, width: width, leaving: true),
      ],
    );
  }

  Widget _positioned(
    FavoriteArenaCardView card,
    FavoritePileLayout layout, {
    required double left,
    required double width,
    bool leaving = false,
  }) {
    final id = card.id;
    final pose = _motion.poseOf(id) ?? layout.poses[id]!;
    final body = Transform.rotate(
      angle: pose.x / 60 * math.pi / 180,
      alignment: Alignment.topCenter,
      child: Transform.scale(
        scale: pose.scale,
        alignment: Alignment.topCenter,
        child: RepaintBoundary(
          child: FavoriteArenaPileCard(
            view: card,
            pose: pose,
            width: width,
            strip: layout.strips[id] ?? pose.height,
            isOpen: !leaving && layout.openId == id,
            showHandle: leaving || widget.cards.length > 1,
            cover: card.hasCover ? _coverOf(card.arena.coverUrl!.trim()) : null,
            onTap: () => layout.openId == id
                ? widget.onOpenArena(card)
                : widget.onOpen(id),
            onRemove: () => widget.onRemove(card),
            onOpenArena: () => widget.onOpenArena(card),
            onReserve: () => widget.onReserve(card),
          ),
        ),
      ),
    );
    return Positioned(
      key: ValueKey('favorite-card-$id'),
      left: left + pose.x,
      top: pose.y,
      width: width,
      height: pose.height,
      // Mesma árvore ao sair: trocar de widget recarregaria a foto.
      child: _draggable(
        id,
        enabled: !leaving && !layout.scrolls,
        child: IgnorePointer(
          ignoring: leaving,
          child: ExcludeSemantics(excluding: leaving, child: body),
        ),
      ),
    );
  }

  /// Com rolagem, o arraste vertical é dela: abrir fica só no toque.
  Widget _draggable(String id,
          {required bool enabled, required Widget child}) =>
      GestureDetector(
        excludeFromSemantics: true,
        onVerticalDragStart: enabled ? (_) => _onDragStart(id) : null,
        onVerticalDragUpdate: enabled ? _onDragUpdate : null,
        onVerticalDragEnd: enabled
            ? (details) => _onDragEnd(id, details.primaryVelocity ?? 0)
            : null,
        onVerticalDragCancel: enabled ? _onDragCancel : null,
        child: child,
      );
}
