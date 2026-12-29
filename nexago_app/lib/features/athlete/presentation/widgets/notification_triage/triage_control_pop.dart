import 'package:flutter/material.dart';

/// Troca o que flutua no pé da tela: o novo cresce no lugar, o antigo some.
/// Quem está saindo não recebe toque nem fala com o leitor de tela.
class TriageControlPop extends StatelessWidget {
  const TriageControlPop({super.key, required this.child});

  /// `null` = nada. Mude a chave para animar a troca.
  final Widget? child;

  static const Duration _duration = Duration(milliseconds: 260);

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : _duration,
    switchInCurve: Curves.easeOutBack,
    switchOutCurve: Curves.easeInCubic,
    layoutBuilder: (current, previous) => Stack(
      alignment: Alignment.bottomCenter,
      children: [...previous, ?current],
    ),
    transitionBuilder: (child, animation) => AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (_, child) {
        final isLeaving = animation.status == AnimationStatus.reverse;
        return IgnorePointer(
          ignoring: isLeaving,
          child: ExcludeSemantics(
            excluding: isLeaving,
            child: Opacity(
              opacity: animation.value.clamp(0, 1),
              child: Transform.scale(
                scale: 0.9 + 0.1 * animation.value,
                child: child,
              ),
            ),
          ),
        );
      },
    ),
    child: child ?? const SizedBox.shrink(key: ValueKey('nothing')),
  );
}
