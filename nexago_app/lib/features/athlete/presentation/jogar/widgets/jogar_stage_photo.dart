import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'jogar_look.dart';

/// Foto do palco: a arte do esporte com o atleta à direita, sobre um brilho
/// da própria arte, e os véus que dão base ao texto.
///
/// As artes são todas 3:2 com o atleta à direita e o preto à esquerda, então
/// um enquadramento preso à direita serve para qualquer esporte.
class JogarStagePhoto extends StatelessWidget {
  const JogarStagePhoto({
    super.key,
    required this.asset,
    required this.top,
    required this.widthFactor,
    required this.maxHeight,
  });

  final String asset;

  /// Onde a foto começa, a partir do alto do palco.
  final double top;

  /// Largura da foto em relação à tela no celular.
  final double widthFactor;

  /// Teto da altura da foto: no tablet ela para de crescer com a tela.
  final double maxHeight;

  static const double _aspectRatio = 3 / 2;

  /// Quanto a foto passa da borda direita, em relação à largura dela.
  static const double _overhang = 0.04;

  /// O clarão sobe um pouco além da foto, para acender atrás do cabeçalho.
  static const double _glowTop = -0.29;
  static const double _glowHeight = 1.15;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final width = math.min(
            constraints.maxWidth * widthFactor,
            maxHeight * _aspectRatio,
          );
          return Stack(
            fit: StackFit.expand,
            clipBehavior: Clip.none,
            children: [
              const ColoredBox(color: JogarLook.ground),
              Positioned(
                left: 0,
                right: 0,
                top: constraints.maxHeight * _glowTop,
                height: constraints.maxHeight * _glowHeight,
                child: _Glow(asset: asset),
              ),
              Positioned(
                top: top,
                right: -width * _overhang,
                width: width,
                height: width / _aspectRatio,
                child: ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (rect) => const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x00000000),
                      Color(0xFF000000),
                      Color(0xFF000000),
                      Color(0x00000000),
                    ],
                    stops: [0, 0.17, 0.88, 1],
                  ).createShader(rect),
                  child: Image.asset(
                    asset,
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
              const _Veils(),
            ],
          );
        },
      );
}

/// O clarão atrás da foto: a mesma arte decodificada em poucos pixels e
/// esticada. Dá o borrão largo do desenho sem pagar um filtro de desfoque.
class _Glow extends StatelessWidget {
  const _Glow({required this.asset});

  final String asset;

  static const int _pixels = 12;
  static const double _opacity = 0.62;

  @override
  Widget build(BuildContext context) => Image.asset(
        asset,
        cacheWidth: _pixels,
        fit: BoxFit.cover,
        alignment: Alignment.centerRight,
        filterQuality: FilterQuality.high,
        opacity: const AlwaysStoppedAnimation(_opacity),
        excludeFromSemantics: true,
      );
}

class _Veils extends StatelessWidget {
  const _Veils();

  static const double _topHeight = 130;
  static const double _bottomHeight = 170;

  @override
  Widget build(BuildContext context) {
    Color veil(double alpha) => JogarLook.ground.withValues(alpha: alpha);
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [veil(0.78), veil(0.55), veil(0)],
              stops: const [0, 0.38, 0.66],
            ),
          ),
        ),
        Align(
          alignment: Alignment.topCenter,
          child: Container(
            height: _topHeight,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [veil(0.6), veil(0)],
              ),
            ),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            height: _bottomHeight,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [veil(1), veil(0)],
                stops: const [0.2, 1],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
