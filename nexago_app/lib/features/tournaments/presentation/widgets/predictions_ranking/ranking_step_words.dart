import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../domain/predictions/ranking/prediction_ranking_view.dart';
import 'ranking_palette.dart';
import 'ranking_stage_fit.dart';

/// Os números na face do degrau: lugar, pontos e palpites.
class RankingStepWords extends StatelessWidget {
  const RankingStepWords({
    super.key,
    required this.step,
    required this.pointsSize,
    required this.showUnit,
    required this.showPicks,
  });

  final PredictionPodiumStep step;
  final double pointsSize;
  final bool showUnit;
  final bool showPicks;

  static const double _sidePadding = 6;

  @override
  Widget build(BuildContext context) {
    final ink = RankingPalette.medal(step.place).ink;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _sidePadding),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _line('${step.place}º', 18, 22, FontWeight.w800, ink, -0.4),
          RankingPointsCount(points: step.points, size: pointsSize, color: ink),
          if (showUnit) ...[
            const SizedBox(height: RankingStageFit.lineGap),
            _line(step.pointsUnit, 15, 20, FontWeight.w700, ink, -0.2),
          ],
          if (showPicks) ...[
            const SizedBox(height: RankingStageFit.lineGap),
            _line(step.picksLabel, 13, 18, FontWeight.w600, ink, -0.2),
          ],
        ],
      ),
    );
  }

  Widget _line(
    String text,
    double size,
    double line,
    FontWeight weight,
    Color color,
    double spacing,
  ) => Text(
    text,
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.ellipsis,
    style: AppTypography.soraRegular(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: line / size,
      letterSpacing: spacing,
    ),
  );
}

/// Os pontos contando até o valor: do zero na entrada, do valor anterior
/// quando sai resultado com a tela aberta.
class RankingPointsCount extends StatelessWidget {
  const RankingPointsCount({
    super.key,
    required this.points,
    required this.size,
    required this.color,
  });

  final int points;
  final double size;
  final Color color;

  static const Duration _duration = Duration(milliseconds: 700);
  static const double _tracking = -0.06;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: size,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: points.toDouble()),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : _duration,
        curve: Curves.easeOutCubic,
        builder: (_, value, __) => Text(
          '${value.round()}',
          // O corpo já vem medido para a altura do degrau.
          textScaler: TextScaler.noScaling,
          style: AppTypography.mono(
            fontSize: size,
            color: color,
            height: 1,
            letterSpacing: size * _tracking,
          ),
        ),
      ),
    ),
  );
}

/// Nome acima do disco, com a etiqueta de quem olha. A letra cede até o
/// mínimo legível para a palavra mais longa não quebrar no meio.
class RankingStepName extends StatelessWidget {
  const RankingStepName({
    super.key,
    required this.step,
    required this.maxLines,
    required this.textScale,
  });

  final PredictionPodiumStep step;
  final int maxLines;

  /// Já decidida pelo encaixe: pode ser menor que a do sistema.
  final double textScale;

  static const double _minSize = 13;
  static const double _tracking = -0.5;
  static const double _shadowAlpha = 0.9;

  /// Respiro até a borda da tela, e do outro lado quando o nome cabe.
  static const double _edge = 12;
  static const double _firstEdge = 4;

  double get _baseSize => step.place == 1
      ? RankingStageFit.firstNameSize
      : RankingStageFit.sideNameSize;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wanted = _baseSize * textScale;
      final longest = _unbreakable(wanted);
      final outer = step.place == 1 ? _firstEdge : _edge;
      final even = constraints.maxWidth - outer * 2;
      // Sem espaço, o nome lateral avança para o lado do 1º, nunca para
      // a borda da tela.
      final inner = longest <= even ? outer : 0.0;
      final room = constraints.maxWidth - outer - inner;
      final size = longest <= room
          ? wanted
          : math.max(_minSize, wanted * room / longest);
      return Padding(
        padding: EdgeInsets.only(
          left: step.place == 3 ? inner : outer,
          right: step.place == 3 ? outer : inner,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (step.isViewer) ...[
              const _ViewerChip(),
              const SizedBox(height: RankingStageFit.lineGap),
            ],
            _name(size),
          ],
        ),
      );
    },
  );

  Widget _name(double size) => Text(
    step.person.name,
    maxLines: maxLines,
    overflow: TextOverflow.ellipsis,
    textAlign: TextAlign.center,
    textScaler: TextScaler.noScaling,
    style: _style(size).copyWith(
      shadows: [
        Shadow(
          offset: const Offset(0, 1),
          blurRadius: 8,
          color: RankingPalette.ground.withValues(alpha: _shadowAlpha),
        ),
      ],
    ),
  );

  TextStyle _style(double size) => AppTypography.soraRegular(
    fontSize: size,
    color: RankingPalette.ink,
    height: RankingStageFit.nameLeading,
    letterSpacing: _tracking,
  );

  /// O trecho que não pode quebrar: a palavra mais longa ou, com uma linha só,
  /// o nome inteiro.
  double _unbreakable(double size) => step.person.name
      .split(maxLines == 1 ? '\n' : ' ')
      .map((word) => rankingTextWidth(word, _style(size)))
      .fold(0, math.max);
}

/// Largura de uma linha de texto, já na escala final.
double rankingTextWidth(
  String text,
  TextStyle style, {
  TextScaler textScaler = TextScaler.noScaling,
}) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: textScaler,
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

class _ViewerChip extends StatelessWidget {
  const _ViewerChip();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: RankingPalette.contrast,
      borderRadius: BorderRadius.all(Radius.circular(999)),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9),
      child: Text(
        'você',
        style: AppTypography.soraRegular(
          fontSize: 13,
          color: RankingPalette.onContrast,
          height: RankingStageFit.chipHeight / 13,
          letterSpacing: -0.2,
        ),
      ),
    ),
  );
}

/// "2º" e "11 pontos" ao lado do rosto, na faixa. Onde a unidade não cabe
/// (tela de 320, letra grande) os três ficam só com o número: a leitura de
/// tela diz tudo.
class RankingStripLabel extends StatelessWidget {
  const RankingStripLabel({
    super.key,
    required this.place,
    required this.width,
    required this.podium,
  });

  final int place;
  final double width;

  /// Todos os degraus ocupados: a unidade entra em todos ou em nenhum.
  final List<PredictionPodiumStep> podium;

  @override
  Widget build(BuildContext context) {
    final step = place <= podium.length ? podium[place - 1] : null;
    final style = _style(RankingPalette.ink);
    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$placeº',
            style: _style(
              step == null
                  ? RankingPalette.vacantInk
                  : RankingPalette.medal(place).metal,
            ),
          ),
          if (step != null)
            Text(_points(context, step, style), maxLines: 1, style: style),
        ],
      ),
    );
  }

  String _points(
    BuildContext context,
    PredictionPodiumStep step,
    TextStyle style,
  ) {
    final scaler = MediaQuery.textScalerOf(context);
    final fits = podium.every(
      (step) =>
          rankingTextWidth(_withUnit(step), style, textScaler: scaler) <= width,
    );
    return fits ? _withUnit(step) : '${step.points}';
  }

  static String _withUnit(PredictionPodiumStep step) =>
      '${step.points} ${step.pointsUnit}';

  TextStyle _style(Color color) => AppTypography.soraRegular(
    fontSize: 13,
    color: color,
    height: 18 / 13,
    letterSpacing: -0.2,
  );
}
