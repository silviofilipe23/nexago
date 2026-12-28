import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../../../domain/home_pile/home_pile_card.dart';
import 'home_pile_card_frame.dart';
import 'home_pile_card_motion.dart';
import 'home_pile_geometry.dart';
import 'home_pile_motion.dart';
import 'home_pile_swipe_tag.dart';

/// Fecha o leque por fora (retoque na aba Início, prateleira que abre) e diz
/// se ele está aberto e se ainda há cartão na tela.
class HomePileStackController {
  final ValueNotifier<bool> _isFanned = ValueNotifier(false);
  final ValueNotifier<bool> _isClear = ValueNotifier(true);
  VoidCallback? _collapse;

  ValueListenable<bool> get isFanned => _isFanned;

  /// Nenhum cartão desenhado: o último já terminou de sair. Vira um quadro
  /// depois da lista, porque a saída dura mais que ela.
  ValueListenable<bool> get isClear => _isClear;

  void collapse() => _collapse?.call();

  void dispose() {
    _isFanned.dispose();
    _isClear.dispose();
  }
}

/// A pilha de cartões da Início. O da frente se arrasta para o lado ("Depois"
/// ou "Já vi"); os de trás aparecem como abas e vêm para a frente no toque;
/// "1 de N" abre todos em leque.
///
/// Ocupa a área que receber (a margem lateral é da página). Um cartão que sai
/// voa para fora dela, e no leque o da frente desce além da borda de baixo: a
/// página não recorta a pilha e desenha a prateleira por cima.
///
/// A lista manda: quando [cards] muda, cada cartão anda até o lugar novo. Quem
/// sumiu sobe e sai; quem mandou para trás sai pelo lado.
class HomePileStack extends StatefulWidget {
  const HomePileStack({
    super.key,
    required this.cards,
    required this.bodyBuilder,
    required this.swipeAcknowledges,
    required this.onDefer,
    required this.onAcknowledge,
    required this.onBringToFront,
    this.controller,
  });

  /// Da frente para o fundo.
  final List<HomePileCard> cards;

  /// O miolo do cartão, abaixo do cabeçalho e na largura inteira, com
  /// restrições apertadas. É montado também para o segundo da pilha, que
  /// aparece durante o arrasto.
  final Widget Function(BuildContext context, HomePileCard card) bodyBuilder;

  /// Arrastar este cartão é "Já vi" ([onAcknowledge]) em vez de "Depois".
  final bool Function(HomePileCard card) swipeAcknowledges;

  /// Nulo quando não há para onde mandar: o arrasto resiste e volta.
  final ValueChanged<HomePileCard>? onDefer;
  final ValueChanged<HomePileCard> onAcknowledge;
  final ValueChanged<HomePileCard> onBringToFront;
  final HomePileStackController? controller;

  @override
  State<HomePileStack> createState() => _HomePileStackState();
}

class _HomePileStackState extends State<HomePileStack>
    with SingleTickerProviderStateMixin {
  late final HomePileMotion _motion = HomePileMotion(onWake: _startClock);
  late final Ticker _ticker = createTicker(_onTick);
  Duration _lastTick = Duration.zero;

  final ValueNotifier<bool> _isFanned = ValueNotifier(false);

  /// Miolos do build atual: o movimento redesenha a cada quadro sem
  /// reconstruí-los.
  final Map<String, Widget> _bodies = {};

  @override
  void initState() {
    super.initState();
    widget.controller?._collapse = _collapse;
    _motion.sync(widget.cards);
    _publishAfterBuild();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion.still = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void didUpdateWidget(HomePileStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?._collapse = null;
      widget.controller?._collapse = _collapse;
    }
    _motion.sync(widget.cards);
    _publishAfterBuild();
  }

  /// A lista mudou o leque (sobrou um cartão só) ou esvaziou a pilha. Quem
  /// ouve pode reconstruir, e aqui ainda estamos no meio de um build.
  void _publishAfterBuild() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _publishFan();
      _publishClear();
    });
  }

  @override
  void dispose() {
    if (widget.controller?._collapse == _collapse) {
      widget.controller?._collapse = null;
    }
    _ticker.dispose();
    _motion.dispose();
    _isFanned.dispose();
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
    _publishClear();
  }

  // ── Arrasto ─────────────────────────────────────────────────────────────

  HomePileCard? get _frontCard => _motion.front?.card;

  bool _canSwipe(HomePileCard card) =>
      widget.swipeAcknowledges(card) ||
      (widget.onDefer != null && widget.cards.length > 1);

  void _onDragStart(DragStartDetails details, HomePileGeometry geometry) {
    final card = _frontCard;
    // Acima da frente estão as abas: elas só respondem ao toque.
    if (card == null || details.localPosition.dy < geometry.peek) return;
    _motion.startDrag(
      canSwipe: _canSwipe(card),
      acknowledges: widget.swipeAcknowledges(card),
    );
    _dragY = details.globalPosition.dy;
  }

  double _dragY = 0;

  void _onDragUpdate(DragUpdateDetails details) {
    final wasArmed = _motion.swipe.isArmed;
    // O gesto é horizontal e só informa esse eixo; a altura vem da posição.
    final y = details.globalPosition.dy;
    _motion.dragBy(details.delta.dx, y - _dragY);
    _dragY = y;
    if (_motion.swipe.isDragging && _motion.swipe.isArmed != wasArmed) {
      unawaited(HapticFeedback.selectionClick());
    }
  }

  void _onDragEnd(DragEndDetails details) {
    if (!_motion.swipe.isDragging) return;
    final card = _frontCard;
    final thrown = _motion.endDrag(details.velocity.pixelsPerSecond.dx);
    if (!thrown || card == null) return;
    unawaited(HapticFeedback.lightImpact());
    _sendAway(card);
  }

  void _sendAway(HomePileCard card) => widget.swipeAcknowledges(card)
      ? widget.onAcknowledge(card)
      : widget.onDefer?.call(card);

  void _throwFrontBySemantics() {
    final card = _frontCard;
    if (card == null || !_canSwipe(card)) return;
    _motion.throwFront();
    _sendAway(card);
  }

  // ── Leque ───────────────────────────────────────────────────────────────

  void _publishFan() {
    _isFanned.value = _motion.fan.isOpen;
    widget.controller?._isFanned.value = _motion.fan.isOpen;
  }

  void _publishClear() => widget.controller?._isClear.value = _motion.isEmpty;

  void _collapse() {
    if (_motion.closeFan()) _publishFan();
  }

  void _toggleFan() {
    final changed = _motion.fan.isOpen ? _motion.closeFan() : _motion.openFan();
    if (!changed) return;
    unawaited(HapticFeedback.selectionClick());
    _publishFan();
  }

  void _bringToFront(HomePileCard card) {
    unawaited(HapticFeedback.lightImpact());
    _collapse();
    widget.onBringToFront(card);
  }

  /// O toque no cartão inteiro: traz o de trás, ou fecha o leque se já é o da
  /// frente. Uma aba que é só um fio de cor abre o leque.
  VoidCallback? _coverTap(
    HomePileCardMotion motion,
    HomePileGeometry geometry,
  ) {
    if (!motion.isListed) return null;
    if (motion.index == 0) return _motion.fan.isOpen ? _toggleFan : null;
    if (!_motion.fan.isOpen && !geometry.isTabReadable(motion.index)) {
      return _toggleFan;
    }
    return () => _bringToFront(motion.card);
  }

  // ── Desenho ─────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    _bodies.clear();
    return LayoutBuilder(
      builder: (layoutContext, box) {
        final geometry = HomePileGeometry(area: box.biggest);
        _motion.layout(geometry);
        return ValueListenableBuilder<bool>(
          valueListenable: _isFanned,
          builder: (_, isFanned, layers) => GestureDetector(
            excludeFromSemantics: true,
            onHorizontalDragStart: (d) => _onDragStart(d, geometry),
            onHorizontalDragUpdate: _onDragUpdate,
            onHorizontalDragEnd: _onDragEnd,
            onHorizontalDragCancel: _motion.cancelDrag,
            // Só com o leque aberto: fechada, a pilha deixa o arrasto vertical
            // para a página.
            onVerticalDragUpdate: isFanned
                ? (d) => _motion.scrollFanBy(d.delta.dy)
                : null,
            onVerticalDragEnd: isFanned
                ? (d) => _motion.endFanScroll(d.velocity.pixelsPerSecond.dy)
                : null,
            child: layers,
          ),
          child: AnimatedBuilder(
            animation: _motion,
            builder: (_, _) => Stack(
              clipBehavior: Clip.none,
              fit: StackFit.expand,
              children: _layers(geometry),
            ),
          ),
        );
      },
    );
  }

  List<Widget> _layers(HomePileGeometry geometry) {
    final swipe = _motion.swipe;
    final showsTag = swipe.tag.value > 0.01;
    return [
      for (final motion in _motion.layers) ...[
        if (showsTag && motion.id == swipe.cardId) _tag(geometry),
        Positioned(
          key: ValueKey('home-pile-card-${motion.id}'),
          top: geometry.peek,
          left: 0,
          right: 0,
          height: geometry.cardHeight,
          child: _posed(motion, geometry),
        ),
      ],
    ];
  }

  Widget _tag(HomePileGeometry geometry) {
    final swipe = _motion.swipe;
    const inset = 14.0;
    return Positioned(
      key: const ValueKey('home-pile-swipe-tag'),
      top: geometry.peek + geometry.cardHeight * 0.39,
      left: swipe.tagOnLeft ? inset : null,
      right: swipe.tagOnLeft ? null : inset,
      child: IgnorePointer(
        child: Opacity(
          opacity: swipe.tag.value.clamp(0.0, 1.0),
          child: HomePileSwipeTag(
            acknowledges: swipe.acknowledges,
            isArmed: swipe.isArmed,
          ),
        ),
      ),
    );
  }

  Widget _posed(HomePileCardMotion motion, HomePileGeometry geometry) {
    final pose = _motion.poseOf(motion);
    // Gira pela base e encolhe pelo topo, para a aba ficar onde está.
    final lifted = pose.dy - geometry.cardHeight * (1 - pose.scale);
    return Transform(
      alignment: Alignment.bottomCenter,
      transform: Matrix4.translationValues(pose.dx, lifted, 0)
        ..rotateZ(pose.tilt)
        ..scaleByDouble(pose.scale, pose.scale, 1, 1),
      child: IgnorePointer(
        ignoring: !motion.isListed || pose.opacity < 0.5,
        child: Opacity(
          opacity: pose.opacity.clamp(0.0, 1.0),
          child: _framed(motion, pose, geometry),
        ),
      ),
    );
  }

  Widget _framed(
    HomePileCardMotion motion,
    HomePilePose pose,
    HomePileGeometry geometry,
  ) {
    final card = motion.card;
    final isFront = motion.index == 0;
    final coverTap = _coverTap(motion, geometry);
    final frame = HomePileCardFrame(
      card: card,
      body: motion.showsBody
          ? _bodies.putIfAbsent(
              card.id,
              () => widget.bodyBuilder(context, card),
            )
          : null,
      count: motion.count,
      depth: motion.depth.value,
      veil: pose.veil,
      isFront: isFront && motion.flight == HomePileFlight.none,
      isFanned: _motion.fan.isOpen,
      onCounterTap: motion.count > 1 ? _toggleFan : null,
      onCoverTap: coverTap,
    );
    return Semantics(
      container: true,
      explicitChildNodes: isFront,
      sortKey: OrdinalSortKey(motion.index.toDouble()),
      button: !isFront && coverTap != null,
      label: isFront ? null : '${card.label}, ${card.summary}',
      hint: isFront ? null : 'Trazer para a frente',
      onTap: isFront || !motion.isListed ? null : () => _bringToFront(card),
      excludeSemantics: !isFront,
      customSemanticsActions: isFront && _canSwipe(card)
          ? {
              CustomSemanticsAction(
                label: widget.swipeAcknowledges(card) ? 'Já vi' : 'Depois',
              ): _throwFrontBySemantics,
            }
          : null,
      child: frame,
    );
  }
}
