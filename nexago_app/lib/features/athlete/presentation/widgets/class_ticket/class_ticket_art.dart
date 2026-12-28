import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../class_directory/presentation/widgets/imersiva/class_stage_photo.dart'
    show classStageArt;
import '../../../domain/sport_art_catalog.dart';

/// Quanto a foto se apaga.
enum ClassTicketArtMood { lit, faded, off }

/// A foto do esporte no alto do bilhete, a mesma arte padrão das outras telas
/// de aula. Sem esporte (ou sem arte dele), a foto genérica de aula.
class ClassTicketArt extends StatelessWidget {
  const ClassTicketArt({super.key, required this.sport, required this.mood});

  final String? sport;
  final ClassTicketArtMood mood;

  static const _ground = Color(0xFF0A0605);

  /// Onde a foto começa a se desfazer no papel.
  static const double _solid = 0.58;

  @override
  Widget build(BuildContext context) {
    final asset = SportArtCatalog.assetFor(sport);
    final photo = ColorFiltered(
      colorFilter: ColorFilter.matrix(
        _moodMatrix(mood, silhouette: asset != null),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: _ground),
          if (asset != null) _Silhouette(asset: asset) else const _Generic(),
        ],
      ),
    );
    return ClipRect(
      // No claro a foto acaba em corte: desfeita no branco, viraria cinza.
      child: context.themeColors.isDark
          ? ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (rect) => LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.black,
                  AppColors.black,
                  AppColors.black.withValues(alpha: 0),
                ],
                stops: const [0, _solid, 1],
              ).createShader(rect),
              child: photo,
            )
          : photo,
    );
  }
}

/// As artes por esporte têm o atleta à direita e a metade esquerda vazia: a
/// foto sai pelos dois lados, com ele inteiro ao lado da hora.
class _Silhouette extends StatelessWidget {
  const _Silhouette({required this.asset});

  final String asset;

  static const double _aspect = 1536 / 1024;

  /// Enquadramento do desenho, medido com a arte a [_baseHeight].
  static const double _baseHeight = 226;
  static const double _baseWidth = 470;
  static const double _overflowRight = 36;

  /// Até aqui o atleta vai para a borda enquanto a foto cresce; depois ela só
  /// cresce, para ele não sair do bilhete.
  static const double _drift = 84;

  static const _veil = [
    Color(0xB8080504),
    Color(0x6B080504),
    Color(0x00080504),
  ];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final extra = box.maxHeight - _baseHeight;
      final width = math.max(
        _baseWidth + extra * 1.07,
        box.maxHeight * _aspect * 1.04,
      );
      return Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            right: -(_overflowRight + extra.clamp(0, _drift) * 0.69),
            top: -6 + extra.clamp(0, _drift) * 0.09,
            width: width,
            height: width / _aspect,
            child: Image.asset(
              asset,
              fit: BoxFit.cover,
              excludeFromSemantics: true,
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: _veil, stops: [0, .46, .74]),
            ),
          ),
        ],
      );
    },
  );
}

/// A foto genérica é clara de ponta a ponta: véu mais fundo atrás da hora.
class _Generic extends StatelessWidget {
  const _Generic();

  static const _framing = Alignment(0.1, -0.6);
  static const _veil = [
    Color(0xD9080504),
    Color(0xA6080504),
    Color(0x33080504),
  ];

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Image.asset(
        classStageArt,
        fit: BoxFit.cover,
        alignment: _framing,
        excludeFromSemantics: true,
      ),
      const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: _veil, stops: [0, .5, 1]),
        ),
      ),
    ],
  );
}

List<double> _moodMatrix(ClassTicketArtMood mood, {required bool silhouette}) =>
    switch (mood) {
      ClassTicketArtMood.lit => _matrix(light: silhouette ? 1.2 : 1),
      ClassTicketArtMood.faded => _matrix(gray: 0.8, light: 0.72),
      ClassTicketArtMood.off => _matrix(gray: 1, light: 0.6),
    };

/// Tira [gray] da cor e multiplica a luz por [light].
List<double> _matrix({double gray = 0, double light = 1}) {
  const r = 0.2126, g = 0.7152, b = 0.0722;
  final keep = 1 - gray;
  double mix(double weight, {bool own = false}) =>
      light * (weight * gray + (own ? keep : 0));
  return [
    mix(r, own: true), mix(g), mix(b), 0, 0, //
    mix(r), mix(g, own: true), mix(b), 0, 0,
    mix(r), mix(g), mix(b, own: true), 0, 0,
    0, 0, 0, 1, 0,
  ];
}
