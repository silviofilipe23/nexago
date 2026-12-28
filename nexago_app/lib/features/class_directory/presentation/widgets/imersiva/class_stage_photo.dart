import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../athlete/presentation/jogar/widgets/jogar_look.dart';
import 'class_header_metrics.dart';

/// A mesma foto do card "Aulas e treinos" da aba Jogar.
const classStageArt = 'assets/images/compete/aulas.webp';

/// A foto do topo, de borda a borda e por trás da barra de status, que se
/// desfaz no fundo da tela. Fica atrás da lista e rola mais devagar que ela;
/// com movimento reduzido, rola junto.
class ClassStagePhoto extends StatelessWidget {
  const ClassStagePhoto({
    super.key,
    required this.controller,
    required this.metrics,
  });

  final ScrollController controller;
  final ClassHeaderMetrics metrics;

  /// O enquadramento do desenho: a jogadora inteira à esquerda, o parceiro à
  /// direita.
  static const Alignment framing = Alignment(0.342, -1);
  static const double _lag = 0.4;

  /// Quanto a foto apaga até o título chegar à barra, no escuro.
  static const double _dim = 0.75;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final still = MediaQuery.disableAnimationsOf(context);
    final height = metrics.photoHeight;

    return IgnorePointer(
      child: AnimatedBuilder(
        animation: controller,
        child: RepaintBoundary(
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                classStageArt,
                fit: BoxFit.cover,
                alignment: framing,
                excludeFromSemantics: true,
              ),
              CustomPaint(
                painter: _VeilPainter(
                  metrics: metrics,
                  canvas: colors.canvas,
                  isDark: colors.isDark,
                ),
              ),
            ],
          ),
        ),
        builder: (context, child) {
          final offset = classScrollOffset(controller);
          final scrolled = math.max(0.0, offset);
          final pull = math.max(0.0, -offset);
          final shift = still ? scrolled : scrolled * (1 - _lag);
          if (shift >= height) return const SizedBox.shrink();
          // No claro ela não apaga: o título segue claro até o vidro chegar.
          final dim = colors.isDark ? _dim * metrics.condensed(offset) : 0.0;
          return Align(
            alignment: Alignment.topCenter,
            child: Transform(
              alignment: Alignment.topCenter,
              transform: Matrix4.translationValues(0, -shift, 0)
                ..scaleByDouble(
                  1 + pull / height,
                  1 + pull / height,
                  1,
                  1,
                ),
              child: SizedBox(
                width: double.infinity,
                height: height,
                child: DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: BoxDecoration(
                    color: colors.canvas.withValues(alpha: dim),
                  ),
                  child: child,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Os véus: escuro no alto (relógio) e atrás do título, e o degradê que leva a
/// foto até o fundo do tema.
class _VeilPainter extends CustomPainter {
  const _VeilPainter({
    required this.metrics,
    required this.canvas,
    required this.isDark,
  });

  final ClassHeaderMetrics metrics;
  final Color canvas;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    Color veil(double alpha) => JogarLook.ground.withValues(alpha: alpha);

    void gradient(List<(double, Color)> stops) => canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [for (final (_, color) in stops) color],
              stops: [
                for (final (y, _) in stops) (y / size.height).clamp(0.0, 1.0),
              ],
            ).createShader(rect),
        );

    // Pontos do desenho, presos às peças que eles protegem.
    final head = [
      (0.0, veil(0.52)),
      (metrics.backTop + 17, veil(0.10)),
      (metrics.titleTop - 38, veil(0.06)),
      (metrics.titleTop + 36, veil(0.66)),
    ];
    if (isDark) {
      gradient([
        ...head,
        (metrics.filtersTop + 28, veil(0.80)),
        (metrics.filtersTop + 150, this.canvas),
      ]);
    } else {
      gradient([
        ...head,
        (metrics.filtersTop - 8, veil(0.62)),
        (metrics.filtersTop + 70, veil(0)),
      ]);
      gradient([
        (metrics.filtersTop - 14, this.canvas.withValues(alpha: 0)),
        (metrics.filtersTop + 124, this.canvas),
      ]);
    }

    // Um pouco mais de base atrás do título, que começa na parte clara.
    final center = Offset(metrics.margins.left + 60, metrics.titleTop + 34);
    const radius = 320.0;
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..scale(1, 150 / radius)
      ..drawCircle(
        Offset.zero,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [veil(0.46), veil(0)],
          ).createShader(
            Rect.fromCircle(center: Offset.zero, radius: radius),
          ),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_VeilPainter old) =>
      old.metrics != metrics || old.canvas != canvas || old.isDark != isDark;
}
