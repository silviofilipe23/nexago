import 'package:flutter/material.dart';

import '../../../../../core/theme/app_motion.dart';
import 'jogar_look.dart';

/// Card tocável do hub: o fundo ([background], foto ou cor), o toque por cima
/// dele e o conteúdo por cima do toque. Encolhe de leve enquanto pressionado.
class JogarPressable extends StatefulWidget {
  const JogarPressable({
    super.key,
    required this.semanticLabel,
    required this.onTap,
    required this.background,
    required this.child,
    this.edge,
    this.radius = JogarLook.cardRadius,
  });

  /// Lido no lugar dos textos do card: título, selo e descrição numa frase.
  final String semanticLabel;
  final VoidCallback onTap;
  final Widget background;
  final Widget child;
  final JogarEdgeLight? edge;
  final double radius;

  @override
  State<JogarPressable> createState() => _JogarPressableState();
}

class _JogarPressableState extends State<JogarPressable> {
  static const double _pressedScale = 0.97;

  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      excludeSemantics: true,
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed && !still ? _pressedScale : 1,
        duration: AppMotion.fast,
        curve: AppMotion.curve,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(widget.radius),
          child: CustomPaint(
            foregroundPainter: widget.edge,
            child: Stack(
              children: [
                Positioned.fill(child: widget.background),
                Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    onTap: widget.onTap,
                    onHighlightChanged: _setPressed,
                    child: widget.child,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Clubinho, 3 abertos. Entre na lista": o que o leitor de tela diz de um
/// jeito de jogar.
String jogarDoorSemanticLabel({
  required String title,
  required String description,
  String? badge,
}) =>
    badge == null ? '$title. $description' : '$title, $badge. $description';
