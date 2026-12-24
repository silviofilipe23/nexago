import 'dart:math' as math;

/// Medidas da seção Ranking dos palpites que mais de um widget precisa
/// conhecer. O que é de um widget só mora nele.
abstract final class RankingMetrics {
  /// Barra do topo: botões e seletor.
  static const double barHeight = 44;
  static const double barTopGap = 12;

  /// Palco em repouso, da base da barra do topo até o alto da folha.
  static const double stageBody = 412;
  static const double minStageBody = 250;
  static const double _stageBodyShare = 0.49;

  /// O que sobra do palco quando a folha sobe: a faixa com os três rostos.
  static const double stageStrip = 72;

  /// Na largada não há faixa: só um respiro sob a barra.
  static const double lineupStageBody = 404;
  static const double lineupStageStrip = 12;

  /// Raio do alto da folha. O palco passa esse tanto por baixo dela.
  static const double sheetCorner = 24;

  /// Cabeçalho preso da folha "Classificação".
  static const double sheetHeader = 72;

  /// Margem lateral do conteúdo e largura máxima no tablet.
  static const double gutter = 20;
  static const double maxContentWidth = 560;

  /// Altura do palco para um aparelho de [viewportHeight]: a do protótipo no
  /// iPhone comum, menor em tela baixa para a folha não sumir.
  static double stageBodyFor(double viewportHeight, {bool lineup = false}) {
    final full = lineup ? lineupStageBody : stageBody;
    return math.min(
      full,
      math.max(minStageBody, viewportHeight * _stageBodyShare),
    );
  }

  static double stageStripFor({bool lineup = false}) =>
      lineup ? lineupStageStrip : stageStrip;
}
