import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import 'hub_metrics.dart';
import 'hub_palette.dart';
import 'hub_scroll.dart';

/// Luz laranja do canto: desliza com o grupo e sobe com a rolagem.
class HubGlow extends StatelessWidget {
  const HubGlow({super.key, required this.scroll, required this.topInset});

  final HubScroll scroll;
  final double topInset;

  static const double _size = 520;
  static const double _left = -160;
  static const double _top = -257;
  static const double _slidePerGroup = 84;
  static const double _rise = 70;

  @override
  Widget build(BuildContext context) => Positioned(
        left: _left,
        top: _top + topInset,
        width: _size,
        height: _size,
        child: IgnorePointer(
          child: HubScrollBuilder(
            scroll: scroll,
            builder: (context, collapse, child) => Transform.translate(
              offset: Offset(scroll.page * _slidePerGroup, collapse * -_rise),
              child: child,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  stops: const [0, 0.5, 1],
                  colors: context.themeColors.hubGlow,
                ),
              ),
            ),
          ),
        ),
      );
}

/// Os dois véus do topo. O primeiro escurece e desfoca a faixa do cabeçalho
/// enquanto ele condensa; o segundo faz o conteúdo esmaecer antes de
/// encostar no controle.
class HubTopVeil extends StatelessWidget {
  const HubTopVeil({super.key, required this.scroll, required this.topInset});

  final HubScroll scroll;
  final double topInset;

  static const double _height = 163;
  static const double _bandHeight = 125;

  /// O desfoque termina no meio do controle condensado, que esconde a borda.
  static const double _blurHeight = 88;
  static const double _blur = 14;

  /// Abaixo disso o desfoque não se vê, só custa.
  static const double _minBlur = 0.1;

  static const _bandStops = [0.0, 0.4, 0.7, 1.0];
  static const _bandAlphas = [0.92, 0.92, 0.81, 0.0];

  /// Altura (abaixo da área segura) e opacidade do véu do controle.
  static const _fadeAt = [53.0, 89.0, 115.0, 131.0, 147.0, 163.0];
  static const _fadeAlphas = [0.0, 0.96, 0.96, 0.72, 0.28, 0.0];

  @override
  Widget build(BuildContext context) {
    final canvas = context.themeColors.canvas;
    return IgnorePointer(
      child: SizedBox(
        height: topInset + _height,
        child: HubScrollBuilder(
          scroll: scroll,
          builder: (context, collapse, _) => Stack(
            children: [
              if (collapse * _blur > _minBlur) _blurBand(collapse),
              _gradient(
                height: topInset + _bandHeight,
                stops: _bandStops,
                colors: _tints(canvas, _bandAlphas, collapse),
              ),
              _gradient(
                height: topInset + _height,
                stops: [
                  for (final at in _fadeAt)
                    (topInset + at) / (topInset + _height),
                ],
                colors: _tints(canvas, _fadeAlphas, scroll.fade),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Color> _tints(Color canvas, List<double> alphas, double amount) => [
        for (final alpha in alphas) canvas.withValues(alpha: alpha * amount),
      ];

  Widget _blurBand(double amount) => Positioned(
        left: 0,
        right: 0,
        top: 0,
        height: topInset + _blurHeight,
        child: ClipRect(
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(
              sigmaX: _blur * amount,
              sigmaY: _blur * amount,
              tileMode: TileMode.mirror,
            ),
            child: const SizedBox.expand(),
          ),
        ),
      );

  Widget _gradient({
    required double height,
    required List<double> stops,
    required List<Color> colors,
  }) =>
      Positioned(
        left: 0,
        right: 0,
        top: 0,
        height: height,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: stops,
              colors: colors,
            ),
          ),
        ),
      );
}

/// O conteúdo apaga ao chegar na borda de baixo.
class HubBottomFade extends StatelessWidget {
  const HubBottomFade({super.key});

  static const double _alpha = 0.85;
  static const double _solid = 0.1;

  @override
  Widget build(BuildContext context) {
    final canvas = context.themeColors.canvas;
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      height: HubMetrics.bottomFade,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              stops: const [_solid, 1],
              colors: [
                canvas.withValues(alpha: _alpha),
                canvas.withValues(alpha: 0),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
