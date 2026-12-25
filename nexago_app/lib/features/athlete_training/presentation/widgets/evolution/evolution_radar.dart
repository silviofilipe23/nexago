import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../professor_links/presentation/widgets/professor_links_ui.dart';
import '../../../domain/training_evolution.dart';
import 'evolution_geometry.dart';

/// Notas desenhadas no radar. [sport] identifica os eixos: só interpola entre
/// avaliações com os mesmos fundamentos.
@immutable
class EvolutionRadarShape {
  const EvolutionRadarShape({
    required this.sport,
    required this.values,
    this.previous,
  });

  final String sport;
  final List<double> values;
  final List<double>? previous;

  static EvolutionRadarShape lerp(
    EvolutionRadarShape a,
    EvolutionRadarShape b,
    double t,
  ) {
    if (t >= 1 || a.sport != b.sport) return b;
    List<double> mix(List<double> x, List<double> y) => [
          for (var i = 0; i < y.length; i++) lerpDouble(x[i], y[i], t)!,
        ];
    final from = a.previous, to = b.previous;
    return EvolutionRadarShape(
      sport: b.sport,
      values: mix(a.values, b.values),
      previous: from == null || to == null ? to : mix(from, to),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is EvolutionRadarShape &&
      other.sport == sport &&
      listEquals(other.values, values) &&
      listEquals(other.previous, previous);

  @override
  int get hashCode => Object.hash(
        sport,
        Object.hashAll(values),
        previous == null ? null : Object.hashAll(previous!),
      );
}

class _ShapeTween extends Tween<EvolutionRadarShape> {
  _ShapeTween({super.end});

  @override
  EvolutionRadarShape lerp(double t) =>
      EvolutionRadarShape.lerp(begin!, end!, t);
}

/// O polígono do mês sobre o do mês anterior (tracejado). Decorativo para o
/// leitor de tela: os chips em volta dizem as mesmas notas.
class EvolutionRadar extends StatelessWidget {
  const EvolutionRadar({
    super.key,
    required this.shape,
    required this.marks,
    required this.radius,
    this.highlighted,
  });

  /// Sobra em volta para marcador e número da escala não serem cortados.
  static const double margin = 14;

  final EvolutionRadarShape shape;
  final List<EvolutionMark> marks;
  final double radius;

  /// Eixo do fundamento aberto na folha.
  final int? highlighted;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final scaler = MediaQuery.textScalerOf(context);
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: TweenAnimationBuilder<EvolutionRadarShape>(
          tween: _ShapeTween(end: shape),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : AppMotion.slow,
          curve: AppMotion.curve,
          builder: (_, shape, _) => CustomPaint(
            size: Size.square((radius + margin) * 2),
            painter: _RadarPainter(
              shape: shape,
              marks: marks,
              radius: radius,
              highlighted: highlighted,
              ink: colors.onSurface,
              muted: colors.onSurfaceMuted,
              canvasColor: colors.canvas,
              win: colors.win,
              live: colors.live,
              textScaler: scaler,
            ),
          ),
        ),
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  const _RadarPainter({
    required this.shape,
    required this.marks,
    required this.radius,
    required this.highlighted,
    required this.ink,
    required this.muted,
    required this.canvasColor,
    required this.win,
    required this.live,
    required this.textScaler,
  });

  final EvolutionRadarShape shape;
  final List<EvolutionMark> marks;
  final double radius;
  final int? highlighted;
  final Color ink;
  final Color muted;
  final Color canvasColor;
  final Color win;
  final Color live;
  final TextScaler textScaler;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final axes = shape.values.length;

    Paint line(Color color, double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeJoin = StrokeJoin.round
      ..color = color;

    Path polygon(List<double> values) => Path()
      ..addPolygon([
        for (final (i, v) in values.indexed)
          radarPoint(center, radius, v, i, axes),
      ], true);

    final edge = polygon(List.filled(axes, kEvolutionRadarMax));
    canvas.drawPath(edge, Paint()..color = ink.withValues(alpha: 0.035));
    final grid = line(ink.withValues(alpha: 0.10), 1);
    for (var v = kEvolutionRadarMin + 2; v < kEvolutionRadarMax; v += 2) {
      canvas.drawPath(polygon(List.filled(axes, v)), grid);
    }
    for (var i = 0; i < axes; i++) {
      canvas.drawLine(
        center,
        radarPoint(center, radius, kEvolutionRadarMax, i, axes),
        grid,
      );
    }
    canvas.drawPath(edge, line(ink.withValues(alpha: 0.20), 1));

    final now = polygon(shape.values);
    canvas.drawPath(
      now,
      Paint()..color = AppColors.brand.withValues(alpha: 0.30),
    );
    final previous = shape.previous;
    if (previous != null) {
      _drawDashed(
        canvas,
        polygon(previous),
        line(ink.withValues(alpha: 0.75), 1.5),
      );
    }
    canvas.drawPath(now, line(AppColors.brand, 3));

    _scaleLabel(canvas, center, axes, 8);
    _scaleLabel(canvas, center, axes, 10);

    final open = highlighted;
    if (open != null && open < axes) {
      canvas.drawLine(
        center,
        radarPoint(center, radius, kEvolutionRadarMax, open, axes),
        line(ink.withValues(alpha: 0.55), 1.5),
      );
      final at = radarPoint(center, radius, shape.values[open], open, axes);
      final tone = _tone(marks[open]) ?? AppColors.brand;
      // Mais forte que no desenho: aqui o véu da folha escurece por cima.
      canvas.drawCircle(at, 18, Paint()..color = tone.withValues(alpha: 0.40));
      canvas.drawCircle(at, 18, line(tone, 2.5));
    }
    for (final (i, v) in shape.values.indexed) {
      _marker(canvas, radarPoint(center, radius, v, i, axes), marks[i]);
    }
  }

  Color? _tone(EvolutionMark mark) => switch (mark) {
        EvolutionMark.fell => live,
        EvolutionMark.topRise => win,
        EvolutionMark.none => null,
      };

  /// A forma repete o que a cor diz: ▼ caiu, ▲ mais subiu, ponto no resto.
  void _marker(Canvas canvas, Offset at, EvolutionMark mark) {
    final tone = _tone(mark);
    final Path path;
    if (tone == null) {
      path = Path()..addOval(Rect.fromCircle(center: at, radius: 5));
    } else {
      final up = mark == EvolutionMark.topRise ? 1 : -1;
      path = Path()
        ..addPolygon([
          at.translate(0, -9.0 * up),
          at.translate(9, 6.0 * up),
          at.translate(-9, 6.0 * up),
        ], true);
    }
    // Contorno da cor do fundo por baixo: solta o marcador da linha.
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..color = canvasColor,
    );
    canvas.drawPath(path, Paint()..color = tone ?? ink);
  }

  /// Número do anel no meio do lado direito, longe dos eixos.
  void _scaleLabel(Canvas canvas, Offset center, int axes, double value) {
    final apothem = radius * radarFraction(value) * math.cos(math.pi / axes);
    final at = radarAxisPoint(center, apothem, axes ~/ 4 + 0.5, axes);
    for (final halo in [true, false]) {
      final style = ProfessorLinksStyle.mono(10, weight: FontWeight.w600);
      final text = TextPainter(
        text: TextSpan(
          text: value.toStringAsFixed(0),
          style: halo
              ? style.copyWith(
                  foreground: Paint()
                    ..style = PaintingStyle.stroke
                    ..strokeWidth = 3
                    ..strokeJoin = StrokeJoin.round
                    ..color = canvasColor,
                )
              : style.copyWith(color: muted),
        ),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
      )..layout();
      text.paint(canvas, at - text.size.center(Offset.zero));
      text.dispose();
    }
  }

  static void _drawDashed(Canvas canvas, Path path, Paint paint) {
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 8) {
        canvas.drawPath(metric.extractPath(d, d + 4), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_RadarPainter old) =>
      old.shape != shape ||
      !listEquals(old.marks, marks) ||
      old.radius != radius ||
      old.highlighted != highlighted ||
      old.ink != ink ||
      old.muted != muted ||
      old.canvasColor != canvasColor ||
      old.win != win ||
      old.live != live ||
      old.textScaler != textScaler;
}
