import 'package:flutter/material.dart';

import '../../../domain/predictions/ranking/prediction_ranking_view.dart';
import '../tournament_podium/podium_motion.dart';
import 'ranking_avatar.dart';
import 'ranking_palette.dart';
import 'ranking_stage_backdrop.dart';
import 'ranking_stage_fit.dart';
import 'ranking_stage_layout.dart';
import 'ranking_step_block.dart';
import 'ranking_step_words.dart';

/// Entrada "climb": o degrau sobe de baixo, o 3º primeiro e o 1º por último.
class RankingStepClimb extends StatelessWidget {
  const RankingStepClimb({super.key, required this.place, required this.child});

  final int place;
  final Widget child;

  static const double _rise = 220;
  static const Duration _duration = Duration(milliseconds: 560);
  static const Curve _curve = Cubic(0.2, 0.9, 0.25, 1);
  static const List<Duration> _delays = [
    Duration(milliseconds: 140),
    Duration(milliseconds: 70),
    Duration.zero,
  ];

  @override
  Widget build(BuildContext context) => PodiumEntrance(
    delay: _delays[place - 1],
    duration: _duration,
    curve: _curve,
    builder: (value, child) => Transform.translate(
      offset: Offset(0, _rise * (1 - value)),
      child: child,
    ),
    child: child,
  );
}

/// Um lugar do pódio, do degrau em repouso ao rosto na faixa. Com [step] é um
/// botão; sem, é uma vaga.
class RankingStepColumn extends StatelessWidget {
  const RankingStepColumn({
    super.key,
    required this.place,
    required this.step,
    required this.spot,
    required this.fit,
    required this.onOpenPerson,
  });

  final int place;
  final PredictionPodiumStep? step;
  final RankingStepSpot spot;
  final RankingStageFit fit;
  final ValueChanged<String> onOpenPerson;

  static const double _stripGap = 6;

  /// O disco vago flutua acima do tampo em vez de afundar nele.
  static const double _vacantLift = RankingStageLayout.sink + 2;
  static const double _vacantNumeralTop = RankingStepBlock.lid + 12;

  @override
  Widget build(BuildContext context) {
    final step = this.step;
    final content = Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        _block(step),
        if (step != null) _name(step),
        _disc(step),
        _strip(step),
      ],
    );
    return RankingStepClimb(
      place: place,
      child: step == null
          ? IgnorePointer(child: ExcludeSemantics(child: content))
          : PodiumPressable(
              semanticLabel: step.semanticLabel,
              order: place.toDouble(),
              onTap: () => onOpenPerson(step.person.userId),
              child: content,
            ),
    );
  }

  /// Centraliza na coluna do momento um texto quebrado na de repouso.
  double get _restLeft => (spot.width - spot.restWidth) / 2;

  Widget _block(PredictionPodiumStep? step) => Positioned(
    left: 0,
    right: 0,
    top: spot.blockTop - spot.hitTop,
    bottom: 0,
    child: RankingStageFade(
      opacity: fit.layout.solid,
      child: Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          if (step == null)
            RankingStepBlock.vacant(place: place)
          else
            RankingStepBlock.medal(place: place),
          Positioned(
            left: _restLeft,
            width: spot.restWidth,
            top: step == null ? _vacantNumeralTop : fit.wordsTop,
            child: RankingStageFade(
              opacity: fit.layout.words,
              child: _words(step),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _words(PredictionPodiumStep? step) {
    if (step == null) {
      return RankingVacantNumeral(place: place, scale: fit.layout.scale);
    }
    final pointsSize = fit.pointsSize(place);
    return RankingStageMemo(
      cacheKey: (step, pointsSize, fit.showUnit, fit.showPicks),
      builder: (_) => RankingStepWords(
        step: step,
        pointsSize: pointsSize,
        showUnit: fit.showUnit,
        showPicks: fit.showPicks,
      ),
    );
  }

  /// Ancorado pela base: nome de duas linhas cresce para cima.
  Widget _name(PredictionPodiumStep step) {
    final lines = fit.nameLines(step);
    final scale = fit.nameScale(place);
    final width = fit.nameWidth(step, spot.restWidth);
    return Positioned(
      left: (spot.width - width) / 2,
      width: width,
      top: spot.discTop - spot.hitTop - RankingStageFit.nameGap,
      child: FractionalTranslation(
        translation: const Offset(0, -1),
        child: RankingStageFade(
          opacity: fit.layout.words,
          child: RankingStageMemo(
            cacheKey: (step, lines, scale),
            builder: (_) =>
                RankingStepName(step: step, maxLines: lines, textScale: scale),
          ),
        ),
      ),
    );
  }

  Widget _disc(PredictionPodiumStep? step) => Positioned(
    left: spot.discLeft,
    top:
        spot.discTop -
        spot.hitTop -
        (step == null ? _vacantLift * (1 - fit.layout.t) : 0),
    child: step == null
        ? RankingVacantDisc(
            key: ValueKey('ranking-vacant-$place'),
            size: spot.discSize,
          )
        : RankingAvatar(
            person: step.person,
            size: spot.discSize,
            ringColor: RankingPalette.medal(place).metal,
            haloColor: RankingPalette.ground,
          ),
  );

  Widget _strip(PredictionPodiumStep? step) {
    final left = spot.discSize + _stripGap;
    final width =
        fit.layout.stripSlotWidth - RankingStageLayout.stripDisc - _stripGap;
    return Positioned(
      left: left,
      top: spot.discTop - spot.hitTop,
      child: RankingStageFade(
        opacity: fit.layout.strip,
        child: RankingStageMemo(
          cacheKey: (fit.podium, width),
          builder: (_) =>
              RankingStripLabel(place: place, width: width, podium: fit.podium),
        ),
      ),
    );
  }
}
