import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../professor_links/presentation/widgets/professor_links_ui.dart';
import '../../../../professor_mode/domain/professor_evaluations.dart';
import '../../../domain/training_evolution.dart';
import 'evolution_geometry.dart';
import 'evolution_radar.dart';

Color evolutionDeltaColor(double delta, AppThemeColors colors) => delta > 0
    ? colors.win
    : delta < 0
        ? colors.live
        : colors.onSurfaceMuted;

/// Nota geral, legenda e o radar com um chip tocável por fundamento.
class EvolutionHero extends StatelessWidget {
  const EvolutionHero({
    super.key,
    required this.evaluation,
    required this.onOpen,
    this.openKey,
    this.radarKey,
  });

  final ProfessorEvaluation evaluation;
  final ValueChanged<EvolutionFundamental> onOpen;

  /// Fundamento com a folha aberta (fica destacado).
  final String? openKey;

  /// Marca o radar para a página rolar até ele.
  final Key? radarKey;

  static const double _maxWidth = 440;

  /// As peças ficam em volta do radar, em posição fixa: a fonte cresce só até
  /// aqui para caber em 320 px.
  static const double _maxTextScale = 1.15;

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: _maxTextScale,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxWidth),
          child: LayoutBuilder(builder: _build),
        ),
      ),
    );
  }

  Widget _build(BuildContext context, BoxConstraints constraints) {
    final colors = context.themeColors;
    final width = constraints.maxWidth;
    final items = evolutionFundamentals(evaluation);
    final previous = evolutionPreviousValues(evaluation);
    final open = items.indexWhere((f) => f.key == openKey);

    final overall = _overallLines(colors);
    final legend = _legendLines(colors, hasPrevious: previous != null);
    final overallSize = _measure(context, overall, gap: 2);
    final legendSize = _measure(context, [for (final l in legend) l.text],
        gap: 8);
    final layout = EvolutionHeroLayout(
      width: width,
      chips: [for (final f in items) _Chip.measure(context, f, colors)],
      overall: const Offset(10, 4) & overallSize,
      legend: Offset(width - 10 - legendSize.width - 28, 4) &
          Size(legendSize.width + 28, legendSize.height),
    );
    const margin = EvolutionRadar.margin;
    final delta = evaluation.delta;

    return SizedBox(
      height: layout.height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: layout.center.dx - layout.radius - margin,
            top: layout.center.dy - layout.radius - margin,
            child: KeyedSubtree(
              key: radarKey,
              child: EvolutionRadar(
                key: const Key('evolution-radar'),
                shape: EvolutionRadarShape(
                  sport: evaluation.sport,
                  values: [for (final f in items) f.score],
                  previous: previous,
                ),
                marks: [for (final f in items) f.mark],
                radius: layout.radius,
                highlighted: open < 0 ? null : open,
              ),
            ),
          ),
          Positioned(
            left: 10,
            top: 4,
            child: Semantics(
              label: [
                'Nota geral ${evolutionScoreLabel(evaluation.overall)}',
                if (delta != null) evolutionDeltaSpoken(delta),
              ].join(', '),
              excludeSemantics: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, line) in overall.indexed) ...[
                    if (i > 0) const SizedBox(height: 2),
                    Text.rich(line, key: _overallKeys[i], maxLines: 1),
                  ],
                ],
              ),
            ),
          ),
          Positioned(
            right: 10,
            top: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (i, line) in legend.indexed) ...[
                  if (i > 0) const SizedBox(height: 8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text.rich(line.text, maxLines: 1),
                      if (line.stroke != null) ...[
                        const SizedBox(width: 8),
                        CustomPaint(
                          size: const Size(20, 8),
                          painter: _LegendStroke(
                            color: line.stroke!,
                            dashed: line.dashed,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
          for (final (i, f) in items.indexed)
            _place(
              layout.chips[i],
              width,
              _Chip(
                key: Key('evolution-chip-${f.key}'),
                fundamental: f,
                align: _alignOf(layout.chips[i], width),
                open: i == open,
                onTap: () => onOpen(f),
              ),
            ),
        ],
      ),
    );
  }

  static const _overallKeys = [
    null,
    Key('evolution-overall'),
    Key('evolution-overall-delta'),
  ];

  List<TextSpan> _overallLines(AppThemeColors colors) {
    final delta = evaluation.delta;
    return [
      TextSpan(
        text: 'NOTA GERAL',
        style: AppTypography.eyebrow.copyWith(color: colors.onSurfaceMuted),
      ),
      TextSpan(
        text: evolutionScoreLabel(evaluation.overall),
        style: ProfessorLinksStyle.display(48, color: colors.onSurface)
            .copyWith(letterSpacing: -1.9, height: 1.05),
      ),
      if (delta != null)
        TextSpan(
          text: evolutionOverallDeltaLabel(delta, evaluation.period),
          style: ProfessorLinksStyle.mono(
            12,
            color: evolutionDeltaColor(delta, colors),
          ),
        ),
    ];
  }

  List<_LegendLine> _legendLines(
    AppThemeColors colors, {
    required bool hasPrevious,
  }) {
    TextStyle month(Color color) => AppTypography.bodyS
        .copyWith(fontWeight: FontWeight.w600, height: 1.2, color: color);
    return [
      (
        text: TextSpan(
          text: evolutionMonthName(evaluation.period),
          style: month(colors.onSurface),
        ),
        stroke: AppColors.brand,
        dashed: false,
      ),
      if (hasPrevious)
        (
          text: TextSpan(
            text: evolutionMonthName(
              evaluationPreviousPeriod(evaluation.period),
            ),
            style: month(colors.onSurfaceMuted),
          ),
          stroke: colors.onSurface,
          dashed: true,
        ),
      (
        text: TextSpan(
          text: 'ESCALA 2–10',
          style: ProfessorLinksStyle.mono(10.5, color: colors.onSurfaceMuted)
              .copyWith(letterSpacing: 0.8),
        ),
        stroke: null,
        dashed: false,
      ),
    ];
  }

  static Alignment _alignOf(Rect chip, double width) => chip.left == 0
      ? Alignment.centerLeft
      : chip.right == width
          ? Alignment.centerRight
          : Alignment.center;

  /// Ancora na borda do lado do chip: diferença de arredondamento na medida
  /// do texto não corta nem desalinha.
  static Widget _place(Rect rect, double width, Widget chip) {
    final align = _alignOf(rect, width);
    return Positioned(
      top: rect.top,
      height: rect.height,
      left: align == Alignment.centerRight ? null : 0,
      right: align == Alignment.centerLeft ? null : 0,
      child: align == Alignment.center ? Center(child: chip) : chip,
    );
  }
}

typedef _LegendLine = ({TextSpan text, Color? stroke, bool dashed});

/// Tamanho de linhas empilhadas, como os `Text` da tela vão medir.
Size _measure(
  BuildContext context,
  List<TextSpan> lines, {
  required double gap,
}) {
  var width = 0.0, height = gap * (lines.length - 1);
  for (final line in lines) {
    final painter = TextPainter(
      text: TextSpan(
        style: DefaultTextStyle.of(context).style,
        children: [line],
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    if (painter.width > width) width = painter.width;
    height += painter.height;
    painter.dispose();
  }
  return Size(width, height);
}

class _Chip extends StatelessWidget {
  const _Chip({
    super.key,
    required this.fundamental,
    required this.align,
    required this.open,
    required this.onTap,
  });

  final EvolutionFundamental fundamental;
  final Alignment align;
  final bool open;
  final VoidCallback onTap;

  static const double _minHeight = 48;
  static const double _minWidth = 64;
  static const double _padH = 10;

  static Size measure(
    BuildContext context,
    EvolutionFundamental f,
    AppThemeColors colors,
  ) {
    final text = _measure(context, _lines(f, colors), gap: 3);
    final width = text.width + _padH * 2;
    final height = text.height + 4;
    return Size(
      width < _minWidth ? _minWidth : width,
      height < _minHeight ? _minHeight : height,
    );
  }

  /// [ink] pinta tudo de uma cor só (chip aberto, com o fundo invertido).
  static List<TextSpan> _lines(
    EvolutionFundamental f,
    AppThemeColors colors, {
    Color? ink,
  }) {
    final delta = f.delta;
    final arrow = switch (f.mark) {
      EvolutionMark.fell => '▼ ',
      EvolutionMark.topRise => '▲ ',
      EvolutionMark.none => '',
    };
    return [
      TextSpan(
        children: [
          TextSpan(
            text: evolutionScoreLabel(f.score),
            style: ProfessorLinksStyle.display(
              18,
              color: ink ?? colors.onSurface,
            ).copyWith(height: 1.1),
          ),
          if (delta != null)
            TextSpan(
              text: ' $arrow${evolutionDeltaLabel(delta)}',
              style: ProfessorLinksStyle.mono(
                11,
                color: ink ?? evolutionDeltaColor(delta, colors),
              ),
            ),
        ],
      ),
      TextSpan(
        text: f.label,
        style: AppTypography.bodyS.copyWith(
          fontWeight: FontWeight.w600,
          height: 1.2,
          color: ink ?? colors.onSurface.withValues(alpha: 0.8),
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final lines =
        _lines(fundamental, colors, ink: open ? colors.canvas : null);
    final background = open
        ? colors.onSurface
        : switch (fundamental.mark) {
            EvolutionMark.fell => AppColors.live.withValues(alpha: 0.14),
            EvolutionMark.topRise => AppColors.win.withValues(alpha: 0.14),
            EvolutionMark.none => ProfessorLinksStyle.soft(colors),
          };
    return Semantics(
      container: true,
      button: true,
      label: evolutionFundamentalSpoken(fundamental),
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: background,
        borderRadius: AppRadii.mdAll,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: _minWidth),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: _padH),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: align.x < 0
                    ? CrossAxisAlignment.start
                    : align.x > 0
                        ? CrossAxisAlignment.end
                        : CrossAxisAlignment.center,
                children: [
                  Text.rich(lines.first, maxLines: 1),
                  const SizedBox(height: 3),
                  Text.rich(lines.last, maxLines: 1),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LegendStroke extends CustomPainter {
  const _LegendStroke({required this.color, required this.dashed});

  final Color color;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final paint = Paint()
      ..color = color
      ..strokeWidth = dashed ? 1.5 : 3
      ..strokeCap = dashed ? StrokeCap.butt : StrokeCap.round;
    if (!dashed) {
      canvas.drawLine(Offset(1.5, y), Offset(size.width - 1.5, y), paint);
      return;
    }
    for (var x = 0.0; x < size.width; x += 8) {
      canvas.drawLine(Offset(x, y), Offset(x + 4, y), paint);
    }
  }

  @override
  bool shouldRepaint(_LegendStroke old) =>
      old.color != color || old.dashed != dashed;
}
