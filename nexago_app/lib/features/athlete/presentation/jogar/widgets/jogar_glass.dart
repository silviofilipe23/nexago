import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import 'jogar_look.dart';

/// Vidro da aba Jogar: desfoca só o que está atrás dele, sempre recortado.
///
/// Escuro por natureza (fica sobre a foto). A cápsula do cabeçalho usa
/// [strength] para aparecer com a rolagem e [light] para clarear quando a
/// superfície do tema claro passa por baixo.
///
/// A força entra no desfoque e nas cores, e não num `Opacity` por fora: dentro
/// de uma camada com opacidade o `BackdropFilter` não enxerga o fundo.
class JogarGlass extends StatelessWidget {
  const JogarGlass({
    super.key,
    required this.radius,
    this.strength = 1,
    this.light = 0,
    this.child,
  });

  final double radius;
  final double strength;
  final double light;
  final Widget? child;

  static const double _sigma = 22;
  static const Color _darkTint = Color(0x8F14100F);
  static const Color _lightTint = Color(0xC7FFFFFF);

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(radius);
    if (strength <= 0) return child ?? const SizedBox.shrink();

    Color faded(Color color) => color.withValues(alpha: color.a * strength);
    Color white(double alpha) =>
        AppColors.white.withValues(alpha: alpha * strength);
    final edgeTop = Color.lerp(
      AppColors.white.withValues(alpha: 0.34),
      AppColors.black.withValues(alpha: 0.06),
      light,
    )!;
    final edgeBottom = Color.lerp(
      AppColors.white.withValues(alpha: 0.12),
      AppColors.black.withValues(alpha: 0.12),
      light,
    )!;

    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: _sigma * strength,
          sigmaY: _sigma * strength,
        ),
        child: CustomPaint(
          foregroundPainter: JogarEdgeLight(
            radius: borderRadius,
            top: faded(edgeTop),
            bottom: faded(edgeBottom),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: faded(Color.lerp(_darkTint, _lightTint, light)!),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [white(0.13), white(0.04)],
                  stops: const [0, 0.5],
                ),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
