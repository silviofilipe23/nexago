import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../professor_links/presentation/widgets/professor_links_ui.dart';
import '../../../../professor_mode/domain/professor_evaluations.dart';
import '../../../domain/training_evolution.dart';
import 'evolution_hero.dart';
import 'evolution_notes.dart';

/// Detalhe de um fundamento. [all] são as avaliações recebidas: a série sai
/// delas.
Future<void> showEvolutionFundamentalSheet(
  BuildContext context, {
  required ProfessorEvaluation evaluation,
  required EvolutionFundamental fundamental,
  required List<ProfessorEvaluation> all,
}) =>
    showProfessorLinksSheet<void>(
      context,
      builder: (_) => EvolutionFundamentalSheet(
        key: const Key('evolution-sheet'),
        evaluation: evaluation,
        fundamental: fundamental,
        series: evolutionSeries(all, evaluation, fundamental.key),
      ),
    );

class EvolutionFundamentalSheet extends StatelessWidget {
  const EvolutionFundamentalSheet({
    super.key,
    required this.evaluation,
    required this.fundamental,
    required this.series,
  });

  final ProfessorEvaluation evaluation;
  final EvolutionFundamental fundamental;
  final List<EvolutionPoint> series;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final focus = evolutionFocusFor(evaluation.focus, fundamental.label);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 36,
            height: 4,
            margin: const EdgeInsets.only(top: 10, bottom: 8),
            decoration: BoxDecoration(
              color: colors.onSurface.withValues(alpha: 0.30),
              borderRadius: AppRadii.pillAll,
            ),
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              20,
              10,
              20,
              24 + MediaQuery.paddingOf(context).bottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(colors),
                if (series.length > 1) ...[
                  const SizedBox(height: 18),
                  _SeriesChart(label: fundamental.label, series: series),
                ],
                if (evaluation.comment.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  EvolutionComment(evaluation: evaluation),
                ],
                if (focus.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  _focus(colors, focus),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _header(AppThemeColors colors) {
    final f = fundamental;
    final delta = f.delta;
    final month =
        evolutionMonthName(evaluationPreviousPeriod(evaluation.period))
            .toLowerCase();
    return Semantics(
      header: true,
      label: evolutionFundamentalSpoken(f),
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  f.label,
                  key: const Key('evolution-sheet-title'),
                  style: ProfessorLinksStyle.display(
                    22,
                    color: colors.onSurface,
                  ),
                ),
                if (delta != null) ...[
                  const SizedBox(height: 6),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '${delta > 0 ? '▲ ' : delta < 0 ? '▼ ' : ''}'
                              '${evolutionDeltaLabel(delta)}',
                          style: ProfessorLinksStyle.mono(
                            14,
                            color: evolutionDeltaColor(delta, colors),
                          ),
                        ),
                        TextSpan(
                          text: delta == 0 ? ' a $month' : ' vs. $month',
                        ),
                      ],
                    ),
                    key: const Key('evolution-sheet-delta'),
                    style: AppTypography.bodyM.copyWith(
                      height: 1.3,
                      color: colors.onSurfaceMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            evolutionScoreLabel(f.score),
            key: const Key('evolution-sheet-score'),
            style: ProfessorLinksStyle.display(48, color: colors.onSurface)
                .copyWith(letterSpacing: -1.9, height: 1),
          ),
        ],
      ),
    );
  }

  Widget _focus(AppThemeColors colors, List<String> focus) {
    return Container(
      key: const Key('evolution-sheet-focus'),
      constraints: const BoxConstraints(minHeight: 60),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.brand.withValues(alpha: 0.12),
        borderRadius: AppRadii.lgAll,
      ),
      child: Row(
        children: [
          Icon(Icons.flag_outlined, size: 22, color: colors.brandText),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Foco do próximo mês',
                  style: AppTypography.bodyS.copyWith(
                    color: colors.onSurfaceMuted,
                  ),
                ),
                for (final f in focus) ...[
                  const SizedBox(height: 3),
                  Text(
                    f,
                    style:
                        AppTypography.titleS.copyWith(color: colors.onSurface),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Linha do fundamento mês a mês, com o valor em cada ponto.
class _SeriesChart extends StatelessWidget {
  const _SeriesChart({required this.label, required this.series});

  final String label;
  final List<EvolutionPoint> series;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final spoken = [
      for (final p in series)
        '${evolutionMonthName(p.period).toLowerCase()} '
            '${evolutionScoreLabel(p.score)}',
    ].join(', ');
    return MediaQuery.withClampedTextScaling(
      // Valor e mês têm a altura contada no desenho.
      maxScaleFactor: 1.2,
      child: Builder(
        builder: (context) => Semantics(
          image: true,
          label: '$label por mês: $spoken',
          child: CustomPaint(
            key: const Key('evolution-sheet-chart'),
            size: const Size(double.infinity, 118),
            painter: _SeriesPainter(
              series: series,
              ink: colors.onSurface,
              muted: colors.onSurfaceMuted,
              fall: colors.live,
              sheet: colors.surfaceSheet,
              textScaler: MediaQuery.textScalerOf(context),
            ),
          ),
        ),
      ),
    );
  }
}

class _SeriesPainter extends CustomPainter {
  const _SeriesPainter({
    required this.series,
    required this.ink,
    required this.muted,
    required this.fall,
    required this.sheet,
    required this.textScaler,
  });

  final List<EvolutionPoint> series;
  final Color ink;
  final Color muted;
  final Color fall;
  final Color sheet;
  final TextScaler textScaler;

  static const double _top = 32;
  static const double _bottom = 82;
  static const double _axis = 94;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawLine(
      const Offset(0, _axis),
      Offset(size.width, _axis),
      Paint()..color = ink.withValues(alpha: 0.10),
    );
    var low = series.first.score, high = low;
    for (final p in series) {
      if (p.score < low) low = p.score;
      if (p.score > high) high = p.score;
    }
    // Variação de meio ponto não vira penhasco: a altura toda vale ≥ 1.
    final span = high - low < 1 ? 1.0 : high - low;
    final base = (high + low - span) / 2;
    final step = size.width / series.length;
    final points = [
      for (final (i, p) in series.indexed)
        Offset(
          step * (i + 0.5),
          _bottom - (_bottom - _top) * (p.score - base) / span,
        ),
    ];

    final last = series.length - 1;
    final fell = series[last].score < series[last - 1].score;
    Paint line(Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    canvas.drawPath(
      Path()..addPolygon(points.sublist(0, fell ? last : last + 1), false),
      line(AppColors.brand),
    );
    if (fell) canvas.drawLine(points[last - 1], points[last], line(fall));

    for (final (i, at) in points.indexed) {
      final current = i == last;
      if (current) {
        canvas.drawCircle(at, 7, Paint()..color = sheet);
        canvas.drawCircle(
          at,
          5,
          Paint()..color = fell ? fall : AppColors.brand,
        );
      } else {
        canvas.drawCircle(at, 4, Paint()..color = sheet);
        canvas.drawCircle(at, 4, line(AppColors.brand)..strokeWidth = 2);
      }
      _text(
        canvas,
        evolutionScoreLabel(series[i].score),
        ProfessorLinksStyle.mono(
          current ? 13 : 12,
          color: current ? ink : muted,
        ),
        bottomCenter: at.translate(0, -8),
      );
      _text(
        canvas,
        evolutionMonthShort(series[i].period),
        AppTypography.bodyS.copyWith(
          height: 1.2,
          fontWeight: current ? FontWeight.w700 : FontWeight.w400,
          color: current ? ink : muted,
        ),
        bottomCenter: Offset(at.dx, size.height),
      );
    }
  }

  void _text(
    Canvas canvas,
    String text,
    TextStyle style, {
    required Offset bottomCenter,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    )..layout();
    painter.paint(
      canvas,
      bottomCenter.translate(-painter.width / 2, -painter.height),
    );
    painter.dispose();
  }

  @override
  bool shouldRepaint(_SeriesPainter old) =>
      !listEquals(old.series, series) ||
      old.ink != ink ||
      old.muted != muted ||
      old.fall != fall ||
      old.sheet != sheet ||
      old.textScaler != textScaler;
}
