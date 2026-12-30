import 'package:flutter/material.dart';

import 'spot_look.dart';

/// O corpo do estojo: o tampo, a luz do lugar aceso nele, a borda e o lábio.
class SpotCaseBody extends StatelessWidget {
  const SpotCaseBody({
    super.key,
    required this.isLit,
    required this.glowAt,
    required this.child,
    this.glowY = 130,
    this.glow,
    this.edgeTop,
    this.edge,
    this.aura,
    this.radius = SpotLook.caseRadius,
  });

  final bool isLit;

  /// Onde a luz bate no tampo, de -1 a 1.
  final double glowAt;

  /// Altura do centro da luz, a partir do topo.
  final double glowY;

  /// Sem ela, a luz laranja do lugar aceso.
  final Color? glow;

  /// O fio de luz em volta. Sem eles, os da paleta.
  final Color? edgeTop;
  final Color? edge;

  /// Uma luz em volta do estojo inteiro.
  final Color? aura;
  final double radius;
  final Widget child;

  static const double _lipDrop = 7;
  static const double _glowHeight = 420;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final corners = BorderRadius.circular(radius);
    final light = glow ?? palette.caseGlow;
    return CustomPaint(
      foregroundPainter: palette.edge(
        radius,
        top: edgeTop ?? palette.caseEdgeTop,
        bottom: edge,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: corners,
          gradient: SpotPalette.down(
            palette.caseFill,
            stops: const [0, 0.46, 1],
          ),
          boxShadow: [
            if (aura case final aura?) BoxShadow(color: aura, blurRadius: 70),
            BoxShadow(
              color: palette.caseShadow,
              offset: const Offset(0, 28),
              blurRadius: 44,
            ),
            BoxShadow(
              color: palette.lipEdge,
              offset: const Offset(0, _lipDrop + 1),
              spreadRadius: -1,
            ),
            BoxShadow(
              color: palette.lip,
              offset: const Offset(0, _lipDrop),
              spreadRadius: -1,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: corners,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: glowY - _glowHeight / 2,
                height: _glowHeight,
                child: AnimatedOpacity(
                  opacity: isLit ? 1 : 0.2,
                  duration: SpotLook.motion(context, SpotLook.light),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment(glowAt, 0),
                        radius: 0.6,
                        colors: [light, light.withValues(alpha: 0)],
                      ),
                    ),
                  ),
                ),
              ),
              child,
            ],
          ),
        ),
      ),
    );
  }
}
