import 'package:flutter/material.dart';

import '../../../../../../core/theme/app_motion.dart';

/// Toque das peças do consentimento: encolhe de leve enquanto pressionado. É
/// um [InkWell] sem tinta, para manter o foco de teclado.
///
/// O leitor de tela diz só [label], numa frase, no lugar dos textos soltos.
/// [checked] faz da peça uma caixa de marcar, [toggled] um interruptor e
/// [expanded] uma seção que abre; sem nenhum deles é um botão.
class ConsentPressable extends StatefulWidget {
  const ConsentPressable({
    super.key,
    required this.label,
    required this.onTap,
    required this.child,
    this.enabled = true,
    this.radius = 12,
    this.checked,
    this.toggled,
    this.expanded,
    this.liveRegion = false,
    this.onTapDown,
  });

  final String label;
  final VoidCallback onTap;
  final Widget child;
  final bool enabled;
  final double radius;
  final bool? checked;
  final bool? toggled;
  final bool? expanded;

  /// Anuncia a mudança do rótulo sem precisar de foco.
  final bool liveRegion;

  /// Onde o dedo encostou, dentro da peça.
  final ValueChanged<Offset>? onTapDown;

  static const double _scale = 0.975;

  @override
  State<ConsentPressable> createState() => _ConsentPressableState();
}

class _ConsentPressableState extends State<ConsentPressable> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final onTap = widget.enabled ? widget.onTap : null;
    return Semantics(
      container: true,
      button: widget.checked == null && widget.toggled == null,
      checked: widget.checked,
      toggled: widget.toggled,
      expanded: widget.expanded,
      enabled: widget.enabled,
      liveRegion: widget.liveRegion,
      label: widget.label,
      onTap: onTap,
      excludeSemantics: true,
      child: AnimatedScale(
        scale: _pressed && !still ? ConsentPressable._scale : 1,
        duration: AppMotion.fast,
        curve: AppMotion.curve,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            onTapDown: (details) =>
                widget.onTapDown?.call(details.localPosition),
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
