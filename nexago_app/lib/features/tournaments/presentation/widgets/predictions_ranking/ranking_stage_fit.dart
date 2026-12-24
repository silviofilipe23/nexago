import 'dart:math' as math;

import '../../../domain/predictions/ranking/prediction_ranking_view.dart';
import 'ranking_metrics.dart';
import 'ranking_stage_layout.dart';

/// O que cabe de texto no palco em repouso. Em tela baixa ou com letra grande
/// o número dos pontos cede primeiro; depois saem as linhas de apoio, para
/// nenhum texto ficar menor que o mínimo legível.
class RankingStageFit {
  RankingStageFit({
    required this.layout,
    required this.podium,
    required this.textScale,
  });

  final RankingStageLayout layout;
  final List<PredictionPodiumStep> podium;
  final double textScale;

  static const double titleLine = 20;
  static const double progressLine = 18;
  static const double lineGap = 2;
  static const double _titleTop = 14;
  static const double _tightTitleTop = 4;

  static const double nameGap = 9;
  static const double nameLeading = 1.24;
  static const double chipHeight = 20;
  static const double firstNameSize = 18;
  static const double sideNameSize = 14;

  /// Do alto do degrau até o ordinal (o tampo tem 18).
  static const double _wordsTop = 28;
  static const double _tightWordsTop = 22;
  static const double _firstPoints = 80;
  static const double _sidePoints = 54;
  static const double _minPoints = 28;

  /// Em tela baixa, o número lateral nunca alcança o do 1º.
  static const double _sideShare = 0.8;
  static const double _ordinal = 22;
  static const double _unit = lineGap + 20;
  static const double _picks = lineGap + 18;

  /// No palco cheio a última linha pode passar um pouco da folha: a
  /// entrelinha já dá o respiro, e o corpo do protótipo não muda.
  static const double _lastLineSlack = 4;

  /// A altura de linha com letra grande arredonda para cima.
  static const double _tightSlack = 1;

  bool get _tight => layout.scale < 1;
  double get titleTop => _tight ? _tightTitleTop : _titleTop;
  double get wordsTop => _tight ? _tightWordsTop : _wordsTop;

  double get _titleBottom => titleTop + titleLine * textScale;
  double get _progressBottom =>
      _titleBottom + lineGap + progressLine * textScale;

  double _nameSize(int place) => place == 1 ? firstNameSize : sideNameSize;

  /// Espaço de um nome: do alto livre até o disco, sem a etiqueta "você".
  double _nameRoom(PredictionPodiumStep step, double top) {
    final chip = step.isViewer ? chipHeight * textScale + lineGap : 0;
    return _nameBottom(step) - top - chip;
  }

  double _nameLine(int place, [double? scale]) =>
      _nameSize(place) * nameLeading * (scale ?? textScale);

  bool _namesFitBelow(double top) =>
      podium.every((step) => _nameRoom(step, top) >= _nameLine(step.place));

  /// A linha de andamento sai quando empurraria um nome; no palco mais baixo
  /// com letra grande, o nome do torneio também.
  late final bool showProgress = _namesFitBelow(_progressBottom);
  late final bool showTitle = _namesFitBelow(_titleBottom);

  double get _headingBottom => switch ((showTitle, showProgress)) {
    (true, true) => _progressBottom,
    (true, false) => _titleBottom,
    _ => 0,
  };

  int nameLines(PredictionPodiumStep step) =>
      (_nameRoom(step, _headingBottom) /
              _nameLine(step.place, nameScale(step.place)))
          .floor()
          .clamp(1, 2);

  /// Escala da letra do nome. Se o do 1º só tem uma linha, os laterais cedem
  /// (até o corpo normal) para caber em duas abaixo dele: assim o do 1º pode
  /// passar por cima deles e aparecer inteiro.
  double nameScale(int place) => place == 1 ? textScale : _sideNameScale;

  late final double _sideNameScale = _resolveSideNameScale();

  double _resolveSideNameScale() {
    final first = podium.where((step) => step.place == 1).firstOrNull;
    if (first == null || nameLines(first) > 1) return textScale;
    return podium
        .where((step) => step.place != 1)
        .map(
          (step) =>
              _nameRoom(step, _nameBottom(first)) / (_nameLine(step.place, 2)),
        )
        .fold(textScale, math.min)
        .clamp(1.0, textScale);
  }

  double _nameBottom(PredictionPodiumStep step) =>
      layout.restDiscTop(place: step.place, tier: step.tier) - nameGap;

  double _nameTop(PredictionPodiumStep step) =>
      _nameBottom(step) -
      nameLines(step) * _nameLine(step.place, nameScale(step.place)) -
      (step.isViewer ? chipHeight * textScale + lineGap : 0);

  /// Largura do nome. Com uma linha só, o do 1º usa a tela toda, desde que os
  /// nomes laterais estejam abaixo dele.
  double nameWidth(PredictionPodiumStep step, double columnWidth) {
    if (step.place != 1 || nameLines(step) > 1) return columnWidth;
    final clear = podium
        .where((other) => other.place != 1)
        .every((other) => _nameTop(other) >= _nameBottom(step));
    return clear
        ? layout.contentWidth - RankingMetrics.gutter * 2
        : columnWidth;
  }

  double _pointsRoom(
    int tier, {
    required bool withUnit,
    required bool withPicks,
  }) {
    final lines = _ordinal + (withUnit ? _unit : 0) + (withPicks ? _picks : 0);
    return layout.stepHeight(tier) -
        wordsTop +
        (_tight ? -_tightSlack : _lastLineSlack) -
        lines * textScale;
  }

  late final int _lowestTier = podium.fold(
    0,
    (lowest, step) => math.max(lowest, step.tier),
  );

  /// Valem para os três: degrau com e sem "palpites" lado a lado pareceria
  /// erro. A leitura de tela diz a unidade mesmo quando ela não cabe.
  late final bool showPicks =
      _pointsRoom(_lowestTier, withUnit: true, withPicks: true) >= _minPoints;
  late final bool showUnit =
      _pointsRoom(_lowestTier, withUnit: true, withPicks: false) >= _minPoints;

  /// Os dois laterais usam o mesmo corpo, medido pelo mais baixo.
  double pointsSize(int place) {
    final tier = place == 1 ? 0 : _lowestTier;
    final first = _firstPoints * layout.scale;
    final full = place == 1 ? first : math.min(_sidePoints, first * _sideShare);
    return _pointsRoom(
      tier,
      withUnit: showUnit,
      withPicks: showPicks,
    ).clamp(_minPoints, full);
  }
}
