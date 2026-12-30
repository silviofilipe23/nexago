import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import 'evolution_look.dart';

/// Onde está uma carta num instante do movimento.
@immutable
class EvolutionPlace {
  const EvolutionPlace({
    required this.y,
    required this.inset,
    required this.height,
    required this.face,
    required this.openness,
    this.x = 0,
    this.turn = 0,
    this.veil = 0,
  });

  final double x;
  final double y;
  final double turn;

  /// Quanto ela é mais estreita de cada lado, por estar atrás.
  final double inset;
  final double height;

  /// 1 mostra a frente; 0, só o pé.
  final double face;
  final double openness;

  /// Quanto do alto ainda está escondido.
  final double veil;

  EvolutionPlace copyWith({
    double? x,
    double? y,
    double? turn,
    double? face,
    double? veil,
  }) => EvolutionPlace(
    x: x ?? this.x,
    y: y ?? this.y,
    turn: turn ?? this.turn,
    inset: inset,
    height: height,
    face: face ?? this.face,
    openness: openness,
    veil: veil ?? this.veil,
  );

  static EvolutionPlace lerp(EvolutionPlace a, EvolutionPlace b, double t) {
    double mix(double x, double y) => lerpDouble(x, y, t)!;
    return EvolutionPlace(
      x: mix(a.x, b.x),
      y: mix(a.y, b.y),
      turn: mix(a.turn, b.turn),
      inset: mix(a.inset, b.inset).clamp(0, double.infinity),
      height: mix(a.height, b.height),
      face: mix(a.face, b.face),
      openness: mix(a.openness, b.openness),
      veil: mix(a.veil, b.veil).clamp(0, double.infinity),
    );
  }
}

/// O papel de uma carta, com o disco no canto. [veil] corta o alto dela.
class EvolutionCardGround extends StatelessWidget {
  const EvolutionCardGround({
    super.key,
    required this.material,
    required this.child,
    this.veil = 0,
  });

  final EvolutionMaterial material;
  final double veil;
  final Widget child;

  static const double _disc = 220;

  @override
  Widget build(BuildContext context) {
    final isDark = context.themeColors.isDark;
    const radius = BorderRadius.all(Radius.circular(EvolutionLook.radius));
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          top: veil,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              boxShadow: [
                BoxShadow(
                  color: Color(isDark ? 0x6B000000 : 0x33000000),
                  offset: const Offset(0, 9),
                  blurRadius: 16,
                ),
              ],
            ),
          ),
        ),
        ClipRRect(
          clipper: _VeilClipper(veil),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: const Alignment(-0.4, -1),
                end: const Alignment(0.4, 1),
                colors: material.fill,
              ),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Positioned(
                  right: -44,
                  top: -72,
                  width: _disc,
                  height: _disc,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: material.disc,
                    ),
                  ),
                ),
                child,
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 1,
                  child: ColoredBox(color: material.rim),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _VeilClipper extends CustomClipper<RRect> {
  const _VeilClipper(this.veil);

  final double veil;

  @override
  RRect getClip(Size size) => RRect.fromLTRBR(
    0,
    veil,
    size.width,
    size.height,
    const Radius.circular(EvolutionLook.radius),
  );

  @override
  bool shouldReclip(_VeilClipper old) => old.veil != veil;
}
