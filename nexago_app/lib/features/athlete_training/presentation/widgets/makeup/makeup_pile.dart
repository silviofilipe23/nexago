import 'dart:async';
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import 'makeup_card.dart';
import 'makeup_look.dart';
import 'makeup_metrics.dart';

/// Um cartão da pilha.
@immutable
class MakeupPileCard {
  const MakeupPileCard({
    required this.id,
    required this.palette,
    required this.label,
    required this.compact,
    required this.body,
  });

  final String id;
  final MakeupPalette palette;

  /// O que o leitor de tela diz do cartão fechado.
  final String label;
  final Widget compact;
  final Widget body;
}

/// Os cartões sobrepostos como numa carteira, com um aberto. Abre no toque
/// ou, quando a tela não rola, puxando o cartão.
class MakeupPile extends StatefulWidget {
  const MakeupPile({
    super.key,
    required this.cards,
    required this.open,
    required this.metrics,
    required this.onOpen,
  });

  final List<MakeupPileCard> cards;

  /// O índice do cartão aberto.
  final int open;
  final MakeupMetrics metrics;
  final ValueChanged<int> onOpen;

  /// Onde começa o cartão [index] com [open] aberto.
  static double topOf(int index, int open, MakeupMetrics m) =>
      m.compact * index + (index > open ? m.open - m.compact : 0);

  @override
  State<MakeupPile> createState() => _MakeupPileState();
}

/// Quanto cada cartão está aberto (0 a 1) e as alturas da vez.
@immutable
class _Pose {
  const _Pose(this.shares, this.compact, this.open);

  final List<double> shares;
  final double compact;
  final double open;

  double heightOf(int i) => lerpDouble(compact, open, shares[i])!;

  static _Pose lerp(_Pose a, _Pose b, double t) => _Pose(
    [
      for (final (i, share) in b.shares.indexed)
        lerpDouble(a.shares[i], share, t)!,
    ],
    lerpDouble(a.compact, b.compact, t)!,
    lerpDouble(a.open, b.open, t)!,
  );
}

class _MakeupPileState extends State<MakeupPile>
    with SingleTickerProviderStateMixin {
  /// Puxou isto do curso, ou soltou nesta velocidade: abre.
  static const double _openAt = 0.3;
  static const double _flingAt = 500;

  /// Onde o cartão troca o resumo pelo corpo.
  static const double _swapAt = 0.3;

  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: MakeupLook.turn,
    value: 1,
  );
  late _Pose _from = _rest();
  late _Pose _to = _rest();

  /// O cartão puxado e quanto do curso já andou.
  ({int index, double travel})? _pull;

  _Pose _rest() => _Pose(
    [for (var i = 0; i < widget.cards.length; i++) i == widget.open ? 1 : 0],
    widget.metrics.compact,
    widget.metrics.open,
  );

  @override
  void didUpdateWidget(MakeupPile old) {
    super.didUpdateWidget(old);
    final isSamePile =
        old.cards.length == widget.cards.length &&
        old.cards.indexed.every((e) => e.$2.id == widget.cards[e.$1].id);
    if (!isSamePile) {
      _pull = null;
      _from = _to = _rest();
      _turn.value = 1;
    } else if (old.open != widget.open || old.metrics != widget.metrics) {
      _settle();
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  _Pose get _pose {
    final pull = _pull;
    if (pull == null) {
      final t = ClassTicketLook.curve.transform(_turn.value);
      return _Pose.lerp(_from, _to, t);
    }
    final rest = _rest();
    return _Pose(
      [
        for (var i = 0; i < rest.shares.length; i++)
          i == pull.index
              ? pull.travel
              : i == widget.open
              ? 1 - pull.travel
              : 0,
      ],
      rest.compact,
      rest.open,
    );
  }

  /// Vai de onde está para a posição de descanso.
  void _settle() {
    _from = _pose;
    _to = _rest();
    _pull = null;
    if (MediaQuery.disableAnimationsOf(context)) {
      _turn.value = 1;
    } else {
      unawaited(_turn.forward(from: 0));
    }
  }

  void _open(int index) {
    unawaited(HapticFeedback.selectionClick());
    widget.onOpen(index);
  }

  void _drag(int index, DragUpdateDetails details) {
    final course = widget.metrics.open - widget.metrics.compact;
    if (course <= 0 || index == widget.open) return;
    // Os de baixo sobem; os de cima descem.
    final way = index > widget.open ? -1 : 1;
    final before = _pull?.index == index ? _pull!.travel : 0.0;
    setState(
      () => _pull = (
        index: index,
        travel: (before + details.delta.dy * way / course).clamp(0, 1),
      ),
    );
  }

  void _release(int index, double velocity) {
    final pull = _pull;
    if (pull == null) return;
    final way = index > widget.open ? -1 : 1;
    final speed = velocity * way;
    final opens =
        speed > _flingAt || (pull.travel > _openAt && speed > -_flingAt);
    setState(_settle);
    if (opens) _open(index);
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _turn,
    builder: (context, _) {
      final pose = _pose;
      var top = 0.0;
      final placed = <Widget>[];
      for (final (i, card) in widget.cards.indexed) {
        final height = pose.heightOf(i);
        final isLast = i == widget.cards.length - 1;
        placed.add(
          Positioned(
            key: ValueKey(card.id),
            left: 0,
            right: 0,
            top: top,
            height: height + (isLast ? 0 : MakeupLook.tuck),
            child: _card(i, card, pose),
          ),
        );
        top += height;
      }
      return SizedBox(
        height: top,
        child: Stack(clipBehavior: Clip.none, children: placed),
      );
    },
  );

  Widget _card(int index, MakeupPileCard card, _Pose pose) {
    final share = pose.shares[index];
    final pulls = !widget.metrics.scrolls && index != widget.open;
    // O gesto fica fora do que troca no meio do caminho.
    return GestureDetector(
      onVerticalDragUpdate: pulls ? (d) => _drag(index, d) : null,
      onVerticalDragEnd: pulls
          ? (d) => _release(index, d.primaryVelocity ?? 0)
          : null,
      onVerticalDragCancel: pulls ? () => _release(index, 0) : null,
      child: MakeupCardGround(
        palette: card.palette,
        child: Stack(
          children: [
            if (share > _swapAt)
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: widget.metrics.open,
                child: Opacity(
                  opacity: ((share - _swapAt) / (1 - _swapAt)).clamp(0, 1),
                  child: card.body,
                ),
              ),
            if (share <= _swapAt)
              Positioned.fill(
                child: _closed(
                  index,
                  card,
                  pose.compact,
                  (1 - share / _swapAt).clamp(0.0, 1.0),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _closed(
    int index,
    MakeupPileCard card,
    double height,
    double opacity,
  ) {
    return Semantics(
      container: true,
      button: true,
      label: card.label,
      onTap: () => _open(index),
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: Key('training-makeup-class-${card.id}'),
          onTap: () => _open(index),
          splashFactory: NoSplash.splashFactory,
          highlightColor: Colors.transparent,
          hoverColor: Colors.transparent,
          child: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              height: height,
              child: Opacity(opacity: opacity, child: card.compact),
            ),
          ),
        ),
      ),
    );
  }
}
