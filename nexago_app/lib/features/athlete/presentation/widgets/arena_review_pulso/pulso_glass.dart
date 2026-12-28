import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../jogar/widgets/jogar_look.dart' show JogarEdgeLight;
import 'pulso_look.dart';

/// Vidro do palco: desfoca só o pedaço de foto atrás dele.
class PulsoGlass extends StatelessWidget {
  const PulsoGlass({
    super.key,
    required this.child,
    this.color = PulsoLook.glass,
  });

  final Widget child;
  final Color color;

  static const double _sigma = 20;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: AppRadii.pillAll,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: _sigma, sigmaY: _sigma),
          child: CustomPaint(
            foregroundPainter: const JogarEdgeLight(
              radius: AppRadii.pillAll,
              top: PulsoLook.glassEdgeTop,
              bottom: PulsoLook.glassEdgeBottom,
            ),
            child: ColoredBox(color: color, child: child),
          ),
        ),
      );
}

/// Toque do palco: a peça encolhe um pouco sob o dedo.
class PulsoPressable extends StatefulWidget {
  const PulsoPressable({
    super.key,
    required this.onTap,
    required this.child,
    this.radius = AppRadii.pillAll,
    this.selected,
    this.label,
  });

  /// `null` desliga o botão.
  final VoidCallback? onTap;
  final Widget child;
  final BorderRadius radius;

  /// Estado de escolha para o leitor de tela; `null` quando é só um botão.
  final bool? selected;

  /// Substitui o texto de dentro na leitura de tela.
  final String? label;

  @override
  State<PulsoPressable> createState() => _PulsoPressableState();
}

class _PulsoPressableState extends State<PulsoPressable> {
  static const double _pressedScale = 0.96;

  bool _down = false;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Semantics(
          button: true,
          enabled: widget.onTap != null,
          selected: widget.selected,
          label: widget.label,
          child: AnimatedScale(
            scale: _down ? _pressedScale : 1,
            duration: PulsoMotion.of(context, PulsoMotion.press),
            curve: PulsoMotion.ease,
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: widget.onTap,
                borderRadius: widget.radius,
                splashFactory: NoSplash.splashFactory,
                highlightColor: Colors.transparent,
                focusColor: PulsoLook.white(0.16),
                onHighlightChanged: (down) => setState(() => _down = down),
                child: widget.label == null
                    ? widget.child
                    : ExcludeSemantics(child: widget.child),
              ),
            ),
          ),
        ),
      );
}
