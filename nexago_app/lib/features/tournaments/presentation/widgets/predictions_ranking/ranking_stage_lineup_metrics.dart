import 'dart:math' as math;

import 'ranking_stage_layout.dart';
import 'ranking_step_block.dart';

/// Medidas verticais da largada, da base da barra para baixo. Só dependem do
/// palco em repouso: a folha sobe por cima, o conteúdo não anda.
///
/// No palco baixo a conta vem de baixo para cima: o rótulo não entra na folha,
/// os rostos não cobrem os numerais, e o disco tracejado fica com a sobra.
class RankingLineupMetrics {
  RankingLineupMetrics({
    required this.layout,
    required this.textScale,
    required this.bodyLines,
    required this.hasPeople,
  });

  final RankingStageLayout layout;
  final double textScale;
  final int bodyLines;
  final bool hasPeople;

  static const double headlineLeading = 34 / 28;
  static const double bodyLine = 21;
  static const double discGap = 2;
  static const double numeralTop = 12;
  static const double face = 42;

  static const double _headline = 28;
  static const double _tightHeadline = 24;
  static const double _titleTop = 20;
  static const double _minTitleTop = 8;
  static const double _step = 198;
  static const double _disc = 60;

  /// Menor que isso o disco tracejado vira ruído: sai de cena.
  static const double _minDisc = 28;
  static const double _facesFromSheet = 102;
  static const double _labelLine = 20;
  static const double _breath = 4;

  bool get _tight => layout.scale < 1;

  /// Desce com o palco: 20 no cheio, 14 em 320 de altura, 8 em 250.
  double get titleTop =>
      (layout.scale * 40 - 17).clamp(_minTitleTop, _titleTop);
  double get headlineSize => _tight ? _tightHeadline : _headline;
  double get titleGap => _tight ? 4 : 6;
  double get labelGap => _tight ? 6 : 10;

  double get _titleBottom =>
      titleTop +
      titleGap +
      (headlineSize * headlineLeading + bodyLine * bodyLines) * textScale;

  late final double facesTop = math.min(
    layout.restBody - _facesFromSheet * layout.scale,
    layout.restBody - _breath - _labelLine * textScale - labelGap - face,
  );

  late final double blockTop = math.min(
    layout.restBody - _step * layout.scale,
    (hasPeople ? facesTop : layout.restBody) -
        discGap -
        RankingStepBlock.lid -
        numeralTop * layout.scale -
        RankingVacantNumeral.lineHeight * layout.scale,
  );

  /// Zero quando não sobra espaço entre a frase e os degraus.
  late final double disc = _discSize();

  double _discSize() {
    final full = _disc * layout.scale;
    if (!_tight) return full;
    final room = blockTop - discGap - _titleBottom - _breath;
    return room < _minDisc ? 0 : math.min(full, room);
  }

  double get discTop => blockTop - discGap - disc;
}
