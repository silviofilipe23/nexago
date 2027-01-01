import 'package:flutter/widgets.dart';

/// Aparece e some no tempo do relógio da credencial.
///
/// [opacity] é lida a cada quadro; em zero o filho sai da árvore, e só recebe
/// toque e leitura com [isLive].
class CredentialFade extends StatelessWidget {
  const CredentialFade({
    super.key,
    required this.controller,
    required this.opacity,
    required this.isLive,
    required this.child,
    this.drop,
  });

  final Listenable controller;
  final double Function() opacity;
  final bool Function() isLive;

  /// Quanto desce enquanto some.
  final double Function()? drop;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: controller,
        builder: (_, child) {
          final shown = opacity();
          if (shown < 0.02) return const SizedBox.shrink();
          return IgnorePointer(
            ignoring: !isLive(),
            child: ExcludeSemantics(
              excluding: !isLive(),
              child: Transform.translate(
                offset: Offset(0, drop?.call() ?? 0),
                child: Opacity(opacity: shown, child: child),
              ),
            ),
          );
        },
        child: child,
      );
}
