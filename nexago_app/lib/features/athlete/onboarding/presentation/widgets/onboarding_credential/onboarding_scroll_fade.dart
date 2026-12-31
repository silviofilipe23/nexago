import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Apaga o conteúdo que rola perto das bordas, em vez de o cortar.
class OnboardingScrollFade extends StatelessWidget {
  const OnboardingScrollFade({
    super.key,
    this.top = 0,
    this.bottom = _side,
    required this.child,
  });

  static const double _side = 14;

  final double top;
  final double bottom;
  final Widget child;

  @override
  Widget build(BuildContext context) => ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (bounds) {
          final height = math.max(bounds.height, top + bottom + 1);
          return LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              if (top > 0) const Color(0x00000000),
              const Color(0xFF000000),
              const Color(0xFF000000),
              const Color(0x00000000),
            ],
            stops: [
              if (top > 0) 0,
              top / height,
              1 - bottom / height,
              1,
            ],
          ).createShader(bounds);
        },
        child: child,
      );
}
