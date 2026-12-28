import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/theme/app_colors.dart';
import 'class_ticket_look.dart';

/// O bilhete que vira: o ângulo segue o dedo e, ao soltar, assenta na frente
/// ou no verso. [front] e [back] recebem quem vira, para o canto dobrado e os
/// botões. Sem [back], fica parado.
///
/// O verso ocupa o tamanho que a frente pede; se tiver mais o que mostrar,
/// rola por dentro.
class ClassTicketFlip extends StatefulWidget {
  const ClassTicketFlip({super.key, required this.front, required this.back});

  final Widget Function(VoidCallback flip) front;
  final Widget Function(VoidCallback flip)? back;

  @override
  State<ClassTicketFlip> createState() => _ClassTicketFlipState();
}

class _ClassTicketFlipState extends State<ClassTicketFlip>
    with SingleTickerProviderStateMixin {
  static const double _half = math.pi;

  /// Quanto o bilhete gira por ponto arrastado (0,62°).
  static const double _perPoint = 0.62 * math.pi / 180;

  /// Soltar assim já vira: um toque rápido ou quase um terço da largura.
  static const double _flingVelocity = 400;
  static const double _farEnough = 110;

  /// Chega de lado e assenta: mostra que ele vira.
  static const double _entrance = -16 * math.pi / 180;

  /// Em radianos; múltiplo ímpar de π = verso.
  late final AnimationController _angle = AnimationController.unbounded(
    vsync: this,
  );
  bool _isBack = false;
  bool _entered = false;
  double _dragged = 0;

  bool get _flips => widget.back != null;
  double get _rest => _isBack ? _half : 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _enter();
  }

  @override
  void didUpdateWidget(ClassTicketFlip old) {
    super.didUpdateWidget(old);
    // O plano costuma chegar depois do bilhete.
    if (_flips) return _enter();
    if (!_isBack) return;
    // Saiu do ar com o verso à mostra: volta para a frente.
    _isBack = false;
    _angle.value = 0;
  }

  /// Na primeira vez em que há verso.
  void _enter() {
    if (_entered || !_flips) return;
    _entered = true;
    if (MediaQuery.disableAnimationsOf(context)) return;
    _angle.value = _entrance;
    unawaited(_settle(0));
  }

  @override
  void dispose() {
    _angle.dispose();
    super.dispose();
  }

  /// Gira até [target] e guarda o ângulo equivalente entre 0 e π.
  Future<void> _settle(double target) async {
    final duration = ClassTicketLook.motion(context, ClassTicketLook.flip);
    if (duration == Duration.zero) {
      _angle.value = _rest;
      return;
    }
    try {
      await _angle
          .animateTo(target, duration: duration, curve: Curves.easeOutCubic)
          .orCancel;
      _angle.value = _rest;
    } on TickerCanceled {
      // Outro gesto assumiu o bilhete.
    }
  }

  /// [turn]: +1 vira para a direita, −1 para a esquerda, 0 volta ao lugar.
  void _turn(int turn) {
    final target = _rest + turn * _half;
    if (turn != 0) {
      unawaited(HapticFeedback.selectionClick());
      setState(() => _isBack = !_isBack);
    }
    unawaited(_settle(target));
  }

  void _flip() => _turn(1);

  void _onDragStart(DragStartDetails _) {
    _angle.stop();
    _dragged = 0;
    _angle.value = _rest;
  }

  void _onDragUpdate(DragUpdateDetails details) {
    _dragged += details.primaryDelta ?? 0;
    _angle.value =
        _rest + (_dragged * _perPoint).clamp(-_half, _half).toDouble();
  }

  void _onDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (velocity.abs() > _flingVelocity) return _turn(velocity.sign.toInt());
    if (_dragged.abs() > _farEnough) return _turn(_dragged.sign.toInt());
    _turn(0);
  }

  @override
  Widget build(BuildContext context) {
    final back = widget.back;
    final front = RepaintBoundary(child: widget.front(_flip));
    final verso = back == null ? null : RepaintBoundary(child: back(_flip));
    return GestureDetector(
      onHorizontalDragStart: _flips ? _onDragStart : null,
      onHorizontalDragUpdate: _flips ? _onDragUpdate : null,
      onHorizontalDragEnd: _flips ? _onDragEnd : null,
      excludeFromSemantics: true,
      child: AnimatedBuilder(
        animation: _angle,
        builder: (context, _) {
          final showsBack = math.cos(_angle.value) < 0;
          return _Turned(
            angle: _angle.value,
            child: Stack(
              fit: StackFit.passthrough,
              children: [
                _Side(visible: !showsBack, child: front),
                if (verso != null)
                  Positioned.fill(
                    child: _Side(
                      visible: showsBack,
                      child: Transform.flip(flipX: true, child: verso),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// A perspectiva, o leve recuo e a sombra de quem sai da luz.
class _Turned extends StatelessWidget {
  const _Turned({required this.angle, required this.child});

  final double angle;
  final Widget child;

  static const double _distance = 1200;
  static const double _shrink = 0.05;
  static const double _shade = 0.5;

  @override
  Widget build(BuildContext context) {
    final aside = math.sin(angle).abs();
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()
        ..setEntry(3, 2, -1 / _distance)
        ..rotateY(angle)
        ..scaleByDouble(1 - _shrink * aside, 1 - _shrink * aside, 1, 1),
      child: ColorFiltered(
        colorFilter: ColorFilter.mode(
          AppColors.black.withValues(alpha: _shade * aside),
          BlendMode.srcATop,
        ),
        child: child,
      ),
    );
  }
}

/// Uma face. A escondida guarda o lugar e o estado, mas sai do toque, do foco
/// e do leitor de tela.
class _Side extends StatelessWidget {
  const _Side({required this.visible, required this.child});

  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) => Visibility(
    visible: visible,
    maintainState: true,
    maintainAnimation: true,
    maintainSize: true,
    child: ExcludeFocus(excluding: !visible, child: child),
  );
}

/// O bilhete respira uma vez quando [trigger] muda: a resposta foi aceita.
class ClassTicketPulse extends StatefulWidget {
  const ClassTicketPulse({
    super.key,
    required this.trigger,
    required this.child,
  });

  final Object? trigger;
  final Widget child;

  @override
  State<ClassTicketPulse> createState() => _ClassTicketPulseState();
}

class _ClassTicketPulseState extends State<ClassTicketPulse>
    with SingleTickerProviderStateMixin {
  static const double _swell = 1.018;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: ClassTicketLook.pulse,
  );
  late final Animation<double> _scale = TweenSequence<double>(
    [
      TweenSequenceItem(tween: Tween(begin: 1, end: _swell), weight: 1),
      TweenSequenceItem(tween: Tween(begin: _swell, end: 1), weight: 1),
    ],
  ).animate(CurvedAnimation(parent: _controller, curve: ClassTicketLook.curve));

  @override
  void didUpdateWidget(ClassTicketPulse old) {
    super.didUpdateWidget(old);
    if (old.trigger == widget.trigger) return;
    if (MediaQuery.disableAnimationsOf(context)) return;
    unawaited(_controller.forward(from: 0));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ScaleTransition(scale: _scale, child: widget.child);
}
