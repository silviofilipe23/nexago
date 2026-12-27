import 'package:flutter/material.dart';

import '../../../../../../core/theme/app_motion.dart';

/// Toque das peças da súmula: encolhe de leve enquanto pressionado. É um
/// [InkWell] sem tinta, para manter foco de teclado e o gesto do sistema.
///
/// [child] e [label] ficam separados de propósito: o leitor de tela diz só
/// [label], numa frase, no lugar dos textos soltos da peça.
class SumulaPressable extends StatefulWidget {
  const SumulaPressable({
    super.key,
    required this.label,
    required this.onTap,
    required this.child,
    this.radius = 999,
    this.selected,
    this.inkKey,
  });

  final String label;
  final VoidCallback onTap;
  final Widget child;
  final double radius;

  /// `null` quando a peça não é de escolher.
  final bool? selected;

  /// Chave do alvo de toque.
  final Key? inkKey;

  static const double scale = 0.97;

  @override
  State<SumulaPressable> createState() => _SumulaPressableState();
}

class _SumulaPressableState extends State<SumulaPressable> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      container: true,
      button: true,
      selected: widget.selected,
      label: widget.label,
      onTap: widget.onTap,
      excludeSemantics: true,
      child: AnimatedScale(
        scale: _pressed && !still ? SumulaPressable.scale : 1,
        duration: AppMotion.fast,
        curve: AppMotion.curve,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: widget.inkKey,
            onTap: widget.onTap,
            onHighlightChanged: (on) => setState(() => _pressed = on),
            borderRadius: BorderRadius.circular(widget.radius),
            splashFactory: NoSplash.splashFactory,
            highlightColor: Colors.transparent,
            hoverColor: Colors.transparent,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
