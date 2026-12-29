import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import 'not_going_look.dart';

/// Uma peça do resultado que chega depois das outras: carimba (cresce demais
/// e assenta) ou só sobe um pouco.
class NotGoingEntrance extends StatelessWidget {
  const NotGoingEntrance.stamp({
    super.key,
    required this.delay,
    required this.child,
    this.alignment = Alignment.center,
  }) : _isStamp = true;

  const NotGoingEntrance.rise({
    super.key,
    required this.child,
    this.delay = Duration.zero,
  }) : alignment = Alignment.center,
       _isStamp = false;

  final Duration delay;
  final Alignment alignment;
  final Widget child;
  final bool _isStamp;

  static const Duration _length = Duration(milliseconds: 320);
  static const double _riseBy = 10;

  /// Onde o carimbo encosta no papel, e o quanto afunda.
  static const double _press = 0.6;
  static const double _from = 1.45;
  static const double _sunk = 0.95;
  static const double _tilt = -0.105;

  @override
  Widget build(BuildContext context) {
    final total = delay + _length;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: NotGoingLook.motion(context, total),
      curve: Interval(
        delay.inMilliseconds / total.inMilliseconds,
        1,
        curve: ClassTicketLook.curve,
      ),
      builder: (_, t, child) => _isStamp ? _stamp(t, child) : _rise(t, child),
      child: child,
    );
  }

  Widget _stamp(double t, Widget? child) {
    final down = (t / _press).clamp(0.0, 1.0);
    final settle = ((t - _press) / (1 - _press)).clamp(0.0, 1.0);
    final scale = down < 1
        ? lerpDouble(_from, _sunk, down)
        : lerpDouble(_sunk, 1, settle);
    return Opacity(
      opacity: down,
      child: Transform.rotate(
        angle: _tilt * (1 - down),
        alignment: alignment,
        child: Transform.scale(
          scale: scale,
          alignment: alignment,
          child: child,
        ),
      ),
    );
  }

  Widget _rise(double t, Widget? child) => Opacity(
    opacity: t.clamp(0.0, 1.0),
    child: Transform.translate(
      offset: Offset(0, _riseBy * (1 - t)),
      child: child,
    ),
  );
}

/// O que só existe enquanto se escreve: recolhe quando o aviso é enviado.
class NotGoingFold extends StatelessWidget {
  const NotGoingFold({super.key, required this.isOpen, required this.child});

  final bool isOpen;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: NotGoingLook.motion(context, NotGoingLook.swap),
    switchInCurve: ClassTicketLook.curve,
    switchOutCurve: ClassTicketLook.curve.flipped,
    transitionBuilder: (child, animation) => SizeTransition(
      sizeFactor: animation,
      alignment: Alignment.topCenter,
      child: FadeTransition(opacity: animation, child: child),
    ),
    child: isOpen ? child : const SizedBox(width: double.infinity),
  );
}

/// Cresce e encolhe com o conteúdo, preso em cima.
class NotGoingGrow extends StatelessWidget {
  const NotGoingGrow({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    // `AnimatedSize` não aceita duração zero: sem movimento, fica de fora.
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return AnimatedSize(
      duration: NotGoingLook.swap,
      curve: ClassTicketLook.curve,
      alignment: Alignment.topCenter,
      child: child,
    );
  }
}

/// Some com o conteúdo nas bordas onde ainda há o que rolar.
class NotGoingEdgeFade extends StatelessWidget {
  const NotGoingEdgeFade({
    super.key,
    required this.controller,
    required this.child,
  });

  final ScrollController controller;
  final Widget child;

  static const double _reach = 16;

  // Lido na pintura: rolar ou mudar de tamanho já repinta a área.
  Shader _mask(Rect bounds) {
    final position = controller.hasClients ? controller.position : null;
    final before = position?.extentBefore ?? 0;
    final after = position?.extentAfter ?? 0;
    final reach = bounds.height <= 0 ? 0.0 : _reach / bounds.height;
    Color edge(double hidden) => AppColors.white.withValues(
      alpha: 1 - (hidden / _reach).clamp(0.0, 1.0),
    );
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      stops: [0, reach.clamp(0.0, 0.5), 1 - reach.clamp(0.0, 0.5), 1],
      colors: [edge(before), AppColors.white, AppColors.white, edge(after)],
    ).createShader(bounds);
  }

  @override
  Widget build(BuildContext context) => ShaderMask(
    blendMode: BlendMode.dstIn,
    shaderCallback: _mask,
    child: child,
  );
}
