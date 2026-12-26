import 'package:flutter/material.dart';

/// Entrada curta: sobe um pouco enquanto aparece. Toca uma vez, ao montar;
/// para tocar de novo, troque a `key`.
class DuelRise extends StatelessWidget {
  const DuelRise({super.key, required this.child, this.enabled = true});

  static const Duration _duration = Duration(milliseconds: 240);
  static const Curve _curve = Cubic(0.2, 0.8, 0.2, 1);
  static const double _distance = 10;

  final Widget child;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final still = !enabled || MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: still ? 1 : 0, end: 1),
      duration: still ? Duration.zero : _duration,
      curve: _curve,
      builder: (_, t, child) => Opacity(
        opacity: t.clamp(0, 1),
        child: Transform.translate(
          offset: Offset(0, _distance * (1 - t)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}
