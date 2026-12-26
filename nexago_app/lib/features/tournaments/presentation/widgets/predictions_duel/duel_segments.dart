import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../domain/predictions/duel/prediction_duel_view.dart';
import '../predictions_ranking/ranking_palette.dart';
import 'duel_metrics.dart';
import 'duel_palette.dart';

/// A fila no alto do palco: um segmento por jogo (ou por horário, quando são
/// muitos). O em cena é mais largo, mais alto e contornado; cheio é palpitado.
class DuelSegments extends StatelessWidget {
  const DuelSegments({
    super.key,
    required this.segments,
    required this.centerY,
    required this.onGoTo,
  });

  static const double _currentFlex = 2.2;
  static const Duration _resize = Duration(milliseconds: 280);
  static const Curve _curve = Cubic(0.2, 0.8, 0.2, 1);

  final List<PredictionDuelSegment> segments;

  /// Onde o traço fica dentro do alvo de toque.
  final double centerY;
  final ValueChanged<String> onGoTo;

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : _resize;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Fila de jogos',
      child: SizedBox(
        height: DuelStageMetrics.tapTarget,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final spans = _spans(constraints.maxWidth);
            return Stack(
              clipBehavior: Clip.none,
              children: [
                for (final (index, segment) in segments.indexed)
                  AnimatedPositioned(
                    key: ValueKey(index),
                    duration: duration,
                    curve: _curve,
                    left: spans[index].$1,
                    width: spans[index].$2,
                    top: 0,
                    bottom: 0,
                    child: _Segment(
                      segment: segment,
                      centerY: centerY,
                      onTap: () => onGoTo(segment.matchId),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// Início e largura de cada segmento. Posições em vez de `Row`: no meio da
  /// animação a soma das larguras pode passar do espaço.
  List<(double, double)> _spans(double width) {
    double flexOf(PredictionDuelSegment s) => s.isCurrent ? _currentFlex : 1;
    final total = segments.fold<double>(0, (sum, s) => sum + flexOf(s));
    var left = 0.0;
    return [
      for (final segment in segments)
        () {
          final span = (left, width * flexOf(segment) / total);
          left += span.$2;
          return span;
        }(),
    ];
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.segment,
    required this.centerY,
    required this.onTap,
  });

  static const double _gap = 2;
  static const double _height = 6;
  static const double _currentHeight = 8;
  static const double _ring = 2;
  static const double _finalRing = 1.5;

  final PredictionDuelSegment segment;
  final double centerY;
  final VoidCallback onTap;

  /// A final sem palpite se anuncia pelo contorno, já que não tem cor dentro.
  bool get _isVacantFinal =>
      segment.tone == PredictionDuelSegmentTone.finalGame && segment.fill <= 0;

  @override
  Widget build(BuildContext context) {
    final height = segment.isCurrent ? _currentHeight : _height;
    return Semantics(
      container: true,
      button: true,
      selected: segment.isCurrent,
      label: segment.semanticLabel,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: _gap,
              right: _gap,
              top: centerY - height / 2,
              height: height,
              child: _bar(MediaQuery.disableAnimationsOf(context)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bar(bool still) => DecoratedBox(
    position: DecorationPosition.foreground,
    decoration: _outline(),
    child: ClipRRect(
      borderRadius: AppRadii.pillAll,
      child: ColoredBox(
        color: segment.isCurrent
            ? Colors.transparent
            : DuelPalette.segmentTrack,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: segment.fill.clamp(0, 1).toDouble()),
          duration: still ? Duration.zero : DuelSegments._resize,
          curve: DuelSegments._curve,
          builder: (_, fill, child) => FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: fill,
            child: child,
          ),
          child: ColoredBox(color: _fillColor),
        ),
      ),
    ),
  );

  ShapeDecoration _outline() {
    final side = switch ((segment.isCurrent, _isVacantFinal)) {
      (true, final vacant) => BorderSide(
        color: vacant ? DuelPalette.finalInk : RankingPalette.ink,
        width: _ring,
        strokeAlign: BorderSide.strokeAlignOutside,
      ),
      (false, true) => const BorderSide(
        color: DuelPalette.finalInk,
        width: _finalRing,
      ),
      (false, false) => BorderSide.none,
    };
    return ShapeDecoration(shape: StadiumBorder(side: side));
  }

  Color get _fillColor => switch (segment.tone) {
    PredictionDuelSegmentTone.plain => RankingPalette.ink,
    PredictionDuelSegmentTone.finalGame => DuelPalette.finalInk,
    PredictionDuelSegmentTone.live => DuelPalette.live,
  };
}
