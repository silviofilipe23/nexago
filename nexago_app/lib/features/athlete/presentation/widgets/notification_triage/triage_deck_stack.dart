import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../../../../../core/theme/app_motion.dart';
import '../../../domain/notification_triage/notification_triage.dart';
import 'triage_deck_card.dart';
import 'triage_deck_card_body.dart';
import 'triage_deck_copy.dart';
import 'triage_deck_geometry.dart';
import 'triage_deck_motion.dart';
import 'triage_menu.dart';

/// O baralho: o cartão da frente se arrasta para o lado ("Depois"); os de trás
/// aparecem como abas e vêm para a frente no toque.
///
/// A lista manda: quando [cards] muda, cada cartão anda até o lugar novo. Quem
/// sumiu desce e apaga; quem foi para trás sai pelo lado. Continua montado sem
/// cartões, com altura zero, para o último terminar de sair.
class TriageDeckStack extends StatefulWidget {
  const TriageDeckStack({
    super.key,
    required this.cards,
    required this.canDefer,
    required this.onPrimary,
    required this.onSecondary,
    required this.onDefer,
    required this.onBringToFront,
    required this.onOpen,
    required this.onMarkRead,
    required this.onDismiss,
  });

  /// Da frente para o fundo.
  final List<TriageCard> cards;

  /// Falso: o arrasto resiste e volta.
  final bool canDefer;
  final void Function(TriageItem item) onPrimary;
  final void Function(TriageItem item) onSecondary;
  final void Function(String id) onDefer;
  final void Function(String id) onBringToFront;
  final void Function(TriageItem item) onOpen;
  final void Function(String id) onMarkRead;
  final void Function(String id) onDismiss;

  @override
  State<TriageDeckStack> createState() => _TriageDeckStackState();
}

class _TriageDeckStackState extends State<TriageDeckStack>
    with SingleTickerProviderStateMixin {
  late final TriageDeckMotion _motion = TriageDeckMotion(onWake: _startClock);
  late final Ticker _ticker = createTicker(_onTick);
  Duration _lastTick = Duration.zero;

  /// Miolos do build atual: o movimento redesenha a cada quadro sem
  /// reconstruí-los.
  final Map<String, Widget> _bodies = {};

  /// As medidas de quando ainda havia cartão: o último sai do lugar onde
  /// estava.
  double _cardHeight = 0;
  double _areaHeight = 0;

  Timer? _hintTimer;
  static const Duration _hintDelay = Duration(seconds: 3);
  static const Duration _hintHold = Duration(milliseconds: 260);

  @override
  void initState() {
    super.initState();
    _motion.sync(widget.cards);
    _hintTimer = Timer(_hintDelay, _hint);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion.still = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void didUpdateWidget(TriageDeckStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget.cards.firstOrNull?.id;
    if (before != widget.cards.firstOrNull?.id) _cancelHint();
    _motion.sync(widget.cards);
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
    _ticker.dispose();
    _motion.dispose();
    super.dispose();
  }

  // ── Relógio ─────────────────────────────────────────────────────────────

  void _startClock() {
    if (_ticker.isActive) return;
    _lastTick = Duration.zero;
    unawaited(_ticker.start());
  }

  void _onTick(Duration elapsed) {
    final seconds =
        (elapsed - _lastTick).inMicroseconds / Duration.microsecondsPerSecond;
    _lastTick = elapsed;
    if (!_motion.tick(seconds) && seconds > 0) _ticker.stop();
  }

  /// Uma vez, ao abrir: o cartão da frente cede para o lado e volta, para
  /// contar que arrasta.
  void _hint() {
    if (_motion.still || !widget.canDefer) return;
    _motion.hint(ends: false);
    _hintTimer = Timer(_hintHold, () => _motion.hint(ends: true));
  }

  void _cancelHint() {
    if (_hintTimer?.isActive ?? false) _motion.hint(ends: true);
    _hintTimer?.cancel();
  }

  // ── Arrasto ─────────────────────────────────────────────────────────────

  void _onDragStart(DragStartDetails details) {
    // Acima da frente estão as abas: elas só respondem ao toque.
    if (details.localPosition.dy < _areaHeight - _cardHeight) return;
    _hintTimer?.cancel();
    _motion.startDrag(canDefer: widget.canDefer);
  }

  void _onDragUpdate(DragUpdateDetails details) {
    final wasArmed = _motion.isArmed;
    _motion.dragBy(details.delta.dx);
    if (_motion.isDragging && _motion.isArmed != wasArmed) {
      unawaited(HapticFeedback.selectionClick());
    }
  }

  void _onDragEnd(DragEndDetails details) {
    final id = _motion.front?.id;
    final isThrown = _motion.endDrag(details.velocity.pixelsPerSecond.dx);
    if (!isThrown || id == null) return;
    unawaited(HapticFeedback.lightImpact());
    widget.onDefer(id);
  }

  // ── Toques ──────────────────────────────────────────────────────────────

  void _bringToFront(TriageCard card) {
    unawaited(HapticFeedback.lightImpact());
    widget.onBringToFront(card.id);
  }

  Future<void> _openMenu(TriageCard card) async {
    _cancelHint();
    final choice = await showTriageMenu(
      context,
      card.item,
      canDefer: widget.canDefer,
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case TriageMenuChoice.open:
        widget.onOpen(card.item);
      case TriageMenuChoice.defer:
        widget.onDefer(card.id);
      case TriageMenuChoice.markRead:
        widget.onMarkRead(card.id);
      case TriageMenuChoice.dismiss:
        widget.onDismiss(card.id);
    }
  }

  // ── Desenho ─────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    _bodies.clear();
    return LayoutBuilder(
      builder: (context, box) {
        _measure(context, box.maxWidth);
        return TweenAnimationBuilder<double>(
          tween: Tween(end: _areaHeight),
          duration: _motion.still ? Duration.zero : AppMotion.slow,
          curve: AppMotion.curve,
          builder: (_, height, _) => SizedBox(
            height: widget.cards.isEmpty ? 0 : height,
            child: GestureDetector(
              excludeFromSemantics: true,
              onHorizontalDragStart: _onDragStart,
              onHorizontalDragUpdate: _onDragUpdate,
              onHorizontalDragEnd: _onDragEnd,
              onHorizontalDragCancel: _motion.cancelDrag,
              child: AnimatedBuilder(
                animation: _motion,
                builder: (_, _) => Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (final motion in _motion.layers)
                      Positioned(
                        key: ValueKey('triage-card-${motion.id}'),
                        // Preso à base: com menos abas o da frente sobe junto
                        // com a altura.
                        top: height - _cardHeight,
                        left: 0,
                        right: 0,
                        height: _cardHeight,
                        child: _posed(motion),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _measure(BuildContext context, double width) {
    _motion.width = width;
    if (widget.cards.isEmpty) return;
    _cardHeight = triageDeckCardHeight(context, widget.cards, width);
    _areaHeight = _cardHeight + TriageDeckGeometry.peekFor(widget.cards.length);
  }

  Widget _posed(TriageDeckCardMotion motion) {
    final pose = motion.pose;
    return Transform(
      // Encolhe pelo topo, para a aba ficar onde está.
      alignment: Alignment.topCenter,
      transform: Matrix4.translationValues(pose.dx, pose.dy, 0)
        ..rotateZ(pose.tilt)
        ..scaleByDouble(pose.scale, pose.scale, 1, 1),
      child: IgnorePointer(
        ignoring: !motion.isListed || pose.opacity < 0.5,
        child: Opacity(
          opacity: pose.opacity.clamp(0.0, 1.0),
          child: _announced(motion, _framed(motion, pose)),
        ),
      ),
    );
  }

  Widget _framed(TriageDeckCardMotion motion, TriageDeckPose pose) {
    final card = motion.card;
    final isFront = motion.index == 0;
    final canBringToFront = motion.isListed && !isFront;
    return TriageDeckCard(
      card: card,
      body: motion.showsBody
          ? _bodies.putIfAbsent(card.id, () => _body(card))
          : null,
      depth: motion.depth.value,
      veil: pose.veil,
      blank: pose.blank,
      tag: _motion.tagOf(motion),
      isTagArmed: motion.flight == TriageDeckFlight.thrown || _motion.isArmed,
      isTagOnLeft: motion.x.value > 0,
      isLive: isFront && motion.flight == TriageDeckFlight.none,
      onMenu: isFront && card.decline == null ? () => _openMenu(card) : null,
      onBringToFront: canBringToFront ? () => _bringToFront(card) : null,
    );
  }

  Widget _body(TriageCard card) => TriageDeckCardBody(
    card: card,
    onPrimary: () => widget.onPrimary(card.item),
    onSecondary: () => widget.onSecondary(card.item),
    onOpen: () => widget.onOpen(card.item),
  );

  /// O leitor de tela encontra o da frente inteiro e, dos de trás, só a aba à
  /// vista.
  Widget _announced(TriageDeckCardMotion motion, Widget child) {
    final card = motion.card;
    final copy = TriageDeckCopy.of(card);
    if (motion.index == 0) {
      return Semantics(
        container: true,
        explicitChildNodes: true,
        sortKey: const OrdinalSortKey(0),
        label: copy.semanticLabel(card, widget.cards.length),
        customSemanticsActions: widget.canDefer
            ? {
                const CustomSemanticsAction(label: 'Deixar para depois'): () =>
                    widget.onDefer(card.id),
              }
            : null,
        child: child,
      );
    }
    final isTab =
        motion.isListed && motion.index < TriageDeckGeometry.visibleCount;
    if (!isTab) return ExcludeSemantics(child: child);
    return Semantics(
      container: true,
      button: true,
      excludeSemantics: true,
      sortKey: OrdinalSortKey(motion.index.toDouble()),
      label: copy.tabSemanticLabel(card),
      onTap: () => _bringToFront(card),
      child: child,
    );
  }
}
