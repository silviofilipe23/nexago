import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/registration_wallet/wallet_copy.dart';
import '../../../domain/registration_wallet/wallet_deadline.dart';
import '../../../domain/registration_wallet/wallet_scene.dart';
import '../registration_spot/spot_look.dart';
import 'wallet_card_back.dart';
import 'wallet_card_body.dart';
import 'wallet_card_front.dart';
import 'wallet_look.dart';
import 'wallet_plan.dart';
import 'wallet_receipts.dart';
import 'wallet_view_data.dart';

/// Onde um cartão está: a altura, o tamanho e o quanto virou (1 = verso).
@immutable
class _Pose {
  const _Pose(this.y, {this.scale = 1, this.turn = 0});

  final double y;
  final double scale;
  final double turn;

  @override
  bool operator ==(Object other) =>
      other is _Pose &&
      other.y == y &&
      other.scale == scale &&
      other.turn == turn;

  @override
  int get hashCode => Object.hash(y, scale, turn);
}

class _PoseTween extends Tween<_Pose> {
  _PoseTween(_Pose end) : super(end: end);

  @override
  _Pose lerp(double t) {
    double mix(double a, double b) => a + (b - a) * t;
    return _Pose(
      mix(begin!.y, end!.y),
      scale: mix(begin!.scale, end!.scale),
      turn: mix(begin!.turn, end!.turn),
    );
  }
}

/// O vão entre a fenda e o bolso: os cartões e, depois, os recibos.
///
/// Empurrar o cartão da frente para dentro da fenda paga; puxar para o bolso
/// troca de meio. Soltar antes devolve o cartão ao lugar.
class WalletCardStage extends StatefulWidget {
  const WalletCardStage({
    super.key,
    required this.data,
    required this.actions,
    required this.plan,
  });

  final WalletViewData data;
  final WalletActions actions;
  final WalletPlan plan;

  /// Quanto o cartão anda para valer.
  static const double payThreshold = 84;
  static const double swapThreshold = 64;

  @override
  State<WalletCardStage> createState() => _WalletCardStageState();
}

class _WalletCardStageState extends State<WalletCardStage> {
  static const double _farthestUp = 190;
  static const double _farthestDown = 220;
  static const double _stiff = 0.2;
  static const double _hidden = 150;

  double? _drag;
  bool _isSwapping = false;
  Timer? _swap;

  WalletViewData get _data => widget.data;
  WalletPlan get _plan => widget.plan;

  bool get _isOpen =>
      _data.stage == WalletStage.choosing &&
      !_data.isBusy &&
      !_data.isEnteringDocument &&
      !_isSwapping;

  /// Rolando, o dedo é da rolagem: sobra o botão.
  bool get _canSwipe => _isOpen && !_plan.isScrollable;

  bool get _isPastPay => (_drag ?? 0) <= -WalletCardStage.payThreshold;
  bool get _isPastSwap =>
      _data.back != null && (_drag ?? 0) >= WalletCardStage.swapThreshold;

  @override
  void didUpdateWidget(WalletCardStage old) {
    super.didUpdateWidget(old);
    if (!_canSwipe) _drag = null;
  }

  @override
  void dispose() {
    _swap?.cancel();
    super.dispose();
  }

  void _onDrag(DragUpdateDetails details) {
    if (!_canSwipe) return;
    final wasPast = _isPastPay || _isPastSwap;
    // Sem outro meio atrás, puxar para baixo não leva a nada: o cartão resiste.
    final isStuck = _data.back == null && (_drag ?? 0) + details.delta.dy > 0;
    setState(
      () => _drag = ((_drag ?? 0) + details.delta.dy * (isStuck ? _stiff : 1))
          .clamp(-_farthestUp, _farthestDown),
    );
    if (!wasPast && (_isPastPay || _isPastSwap)) {
      unawaited(HapticFeedback.selectionClick());
    }
  }

  void _onRelease() {
    final pays = _isPastPay;
    final swaps = _isPastSwap;
    if (_drag == null) return;
    setState(() => _drag = null);
    if (pays) {
      widget.actions.onPay();
    } else if (swaps) {
      _startSwap();
    }
  }

  void _startSwap() {
    if (!_isOpen || _data.back == null) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      widget.actions.onSwap();
      return;
    }
    setState(() => _isSwapping = true);
    _swap = Timer(WalletLook.swap, () {
      if (!mounted) return;
      setState(() => _isSwapping = false);
      widget.actions.onSwap();
    });
  }

  @override
  Widget build(BuildContext context) {
    final front = _data.front;
    final others = [
      for (final card in _data.cards)
        if (card.card != front && card.card != _data.back) card.card,
    ];
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onVerticalDragUpdate: _canSwipe ? _onDrag : null,
      onVerticalDragEnd: _canSwipe ? (_) => _onRelease() : null,
      onVerticalDragCancel: _canSwipe
          ? () => setState(() => _drag = null)
          : null,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final card in others) _card(card),
          if (_data.back case final back?) _card(back),
          _card(front),
          if (_data.stage.isSettled)
            Positioned.fill(
              child: WalletReceipts(
                key: ValueKey(_data.stage),
                data: _data,
                height: _plan.stageHeight,
              ),
            ),
        ],
      ),
    );
  }

  double get _below => _plan.stageHeight + 60;

  _Pose _poseOf(WalletCard card) {
    final stage = _data.stage;
    if (card != _data.front) {
      if (!stage.isBeforeCharge || stage == WalletStage.generating) {
        return _Pose(_below, scale: WalletPlan.backScale);
      }
      if (_data.isEnteringDocument) {
        return _Pose(_below, scale: WalletPlan.backScale);
      }
      if (card != _data.back) {
        return const _Pose(WalletPlan.backY + 12, scale: 0.88);
      }
      if (_isSwapping) return _Pose(_plan.frontY - 10);
      final pull = ((_drag ?? 0) / 150).clamp(0.0, 1.0);
      return _Pose(
        WalletPlan.backY + pull * 34,
        scale: WalletPlan.backScale + pull * 0.05,
      );
    }
    return switch (stage) {
      WalletStage.choosing when _isSwapping => _Pose(_below),
      WalletStage.choosing => _Pose(_plan.frontY + (_drag ?? 0)),
      WalletStage.generating => const _Pose(-74),
      WalletStage.pix ||
      WalletStage.card => const _Pose(WalletPlan.versoY, turn: 1),
      WalletStage.paid || WalletStage.confirmed => _Pose(
        -(_plan.stageHeight + _hidden + 40),
        // A inscrição grátis não tem verso: não houve cobrança.
        turn: card == WalletCard.free ? 0 : 1,
      ),
      WalletStage.expired ||
      WalletStage.cancelled => _Pose(_plan.stageHeight - 64),
    };
  }

  Widget _card(WalletCard card) {
    final isFront = card == _data.front;
    final isDragged = isFront && _drag != null;
    final cardData = _data.cards.firstWhere((c) => c.card == card);
    final canTapBack = card == _data.back && _isOpen;
    final material = WalletMaterial.of(card, isOut: _data.stage.isOut);
    final palette = WalletPalette.of(context);
    // Só o relógio andando reflete no papel.
    final glow = switch (_data.light) {
      WalletLight.counting ||
      WalletLight.low => palette.glow(WalletLight.counting),
      _ => Colors.transparent,
    };
    final isPoseHidden =
        _data.stage.isSettled ||
        (!isFront && (!_data.stage.isBeforeCharge || _data.isEnteringDocument));
    final summary = cardData.summary;
    Widget front() => WalletCardFront(
      data: _data,
      cardData: cardData,
      material: material,
      isFront: isFront,
      height: _plan.stageHeight - _plan.frontY,
      isBlank: _data.stage.isOut,
      hint: _data.stage == WalletStage.choosing
          ? walletSwipeHint(
              card,
              isPastPay: _isPastPay,
              isPastSwap: _isPastSwap,
              canSwipe: _canSwipe,
            )
          : '',
      onAmount: _isOpen && isFront ? widget.actions.onAmount : null,
    );
    return Positioned(
      key: ValueKey(card),
      left: WalletLook.margin,
      right: WalletLook.margin,
      top: 0,
      height: math.max(0, _plan.stageHeight) + _hidden,
      child: ExcludeSemantics(
        excluding: isPoseHidden,
        child: IgnorePointer(
          ignoring: isPoseHidden,
          child: TweenAnimationBuilder<_Pose>(
            tween: _PoseTween(_poseOf(card)),
            duration: isDragged
                ? Duration.zero
                : SpotLook.motion(
                    context,
                    _isSwapping ? WalletLook.swap : WalletLook.move,
                  ),
            curve: _isSwapping ? WalletLook.drop : WalletLook.spring,
            builder: (_, pose, _) {
              final isBack = pose.turn > 0.5;
              return Transform(
                alignment: Alignment.topCenter,
                transform: Matrix4.translationValues(0, pose.y, 0)
                  ..scaleByDouble(pose.scale, pose.scale, 1, 1),
                child: _turned(
                  pose.turn,
                  WalletCardBody(
                    material: material,
                    glow: glow,
                    child: isBack
                        ? _mirrored(
                            WalletCardBack(
                              data: _data,
                              material: material,
                              // Saindo pela fenda, o vão já é o dos recibos.
                              height: math.max(
                                _plan.stageHeight - WalletPlan.versoY,
                                WalletCardBack.need(_data, _plan.scale),
                              ),
                              onCopy: widget.actions.onCopy,
                            ),
                          )
                        : isFront
                        ? front()
                        : Semantics(
                            container: true,
                            button: true,
                            enabled: canTapBack,
                            label: [
                              if (card == WalletCard.free)
                                'Usar a inscrição grátis'
                              else
                                'Pagar com '
                                    '${walletCardName(card).replaceFirst('Cartão', 'cartão')}, '
                                    '${cardData.amount}',
                              ?summary,
                            ].join(', '),
                            onTap: canTapBack ? _startSwap : null,
                            excludeSemantics: true,
                            child: GestureDetector(
                              key: Key('wallet-behind-${card.name}'),
                              behavior: HitTestBehavior.opaque,
                              onTap: canTapBack ? _startSwap : null,
                              child: front(),
                            ),
                          ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  static const double _depth = 1 / 1300;

  Widget _turned(double turn, Widget child) => turn == 0
      ? child
      : Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, _depth)
            ..rotateY(math.pi * turn),
          child: child,
        );

  Widget _mirrored(Widget child) => Transform(
    alignment: Alignment.center,
    transform: Matrix4.rotationY(math.pi),
    child: child,
  );
}
