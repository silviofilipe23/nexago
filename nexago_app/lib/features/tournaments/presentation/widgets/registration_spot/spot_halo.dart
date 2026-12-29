import 'package:flutter/material.dart';

import 'spot_look.dart';

/// A luz do lugar vazio, espalhada no fundo da tela.
class SpotHalo extends StatelessWidget {
  const SpotHalo({
    super.key,
    required this.isLit,
    this.isCentered = false,
    this.color,
    this.shift,
  });

  final bool isLit;
  final bool isCentered;

  /// Sem ela, a luz laranja da paleta.
  final Color? color;

  /// Quanto a luz fica à direita do meio, no lugar de [isCentered].
  final double? shift;

  static const double _size = 580;
  static const double _centerY = 320;

  /// Quanto o lugar aceso fica à direita do meio da tela.
  static const double wellShift = 88;
  static const double _dim = 0.25;

  @override
  Widget build(BuildContext context) {
    final halo = color ?? SpotPalette.of(context).halo;
    final center = MediaQuery.sizeOf(context).width / 2;
    return Positioned(
      left: center + (shift ?? (isCentered ? 0 : wellShift)) - _size / 2,
      top: _centerY - _size / 2,
      child: IgnorePointer(
        child: AnimatedOpacity(
          opacity: isLit ? 1 : _dim,
          duration: SpotLook.motion(context, SpotLook.light),
          child: SizedBox.square(
            dimension: _size,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  stops: const [0, 0.48, 1],
                  colors: [
                    halo,
                    halo.withValues(alpha: halo.a / 3),
                    halo.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
