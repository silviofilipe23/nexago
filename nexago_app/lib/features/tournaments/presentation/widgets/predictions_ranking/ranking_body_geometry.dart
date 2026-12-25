import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../domain/predictions/ranking/prediction_ranking_view.dart';
import 'ranking_capsule.dart';
import 'ranking_dock.dart';
import 'ranking_metrics.dart';
import 'ranking_rows.dart';

/// Contas da folha do Ranking: onde ela está para cada rolagem, para onde
/// assenta e se a linha de quem olha está à vista. Só aritmética.
@immutable
class RankingBodyGeometry {
  const RankingBodyGeometry({
    required this.height,
    required this.topInset,
    required this.bottomInset,
    required this.lineup,
    this.firstRowExtent = 0,
  });

  /// Perto assim do repouso ou da faixa, a folha já está assentada.
  static const double _settledWithin = 2;

  /// Passou deste tanto do caminho, a folha sobe; antes, volta.
  static const double _raiseShare = 0.4;

  /// A linha pode entrar este tanto sob o cabeçalho e ainda conta como vista.
  static const double _seenTolerance = 8;

  /// Respiro entre o que o repouso mostra e a cápsula.
  static const double _restGap = 12;

  /// Com menos palco que isto, o repouso não cede espaço à primeira linha.
  static const double _roomyStageBody = 360;

  /// Título e as duas regras da folha, antes do primeiro resultado.
  @visibleForTesting
  static const double lineupIntro = 172;

  final double height;
  final double topInset;
  final double bottomInset;
  final bool lineup;

  /// Altura da primeira linha da classificação; zero quando não há linhas.
  final double firstRowExtent;

  /// Alto da folha em repouso e presa.
  double get restTop => topInset + _stageBody;
  double get pinnedTop =>
      topInset + RankingMetrics.stageStripFor(lineup: lineup);

  /// Palco em repouso. Cede altura para o começo da folha ficar livre acima
  /// da cápsula: o cabeçalho sempre e, havendo espaço, a primeira linha
  /// inteira (uma linha cortada pela cápsula não se lê). No Focus a doca fica
  /// acima da navegação e o palco cede mais.
  double get _stageBody {
    final capsuleTop = _dockTop - RankingCapsule.height;
    final lead = lineup ? lineupIntro : RankingMetrics.sheetHeader;
    final room = capsuleTop - _restGap - lead - topInset;
    final withRow = room - firstRowExtent;
    final fitted = withRow >= _roomyStageBody ? withRow : room;
    return math.min(
      RankingMetrics.stageBodyFor(height, lineup: lineup),
      math.max(RankingMetrics.minStageBody, fitted),
    );
  }

  /// Rolagem que leva a folha do repouso à faixa.
  double get range => restTop - pinnedTop;

  /// Parte da rolagem que mexe no palco: com a folha presa, só a lista anda.
  /// Além do topo (iOS) é negativa.
  double stageOffsetAt(double offset) => math.min(offset, range);

  /// Puxar além do topo desce a folha junto, sem fresta sob o palco.
  double sheetTopAt(double offset) => restTop - stageOffsetAt(offset);

  double collapseAt(double offset) =>
      range <= 0 ? 0 : (offset / range).clamp(0.0, 1.0);

  bool isRaisedAt(double offset) => offset >= range - _settledWithin;

  /// Para onde a folha vai se for solta em [offset]; nulo se já assentou.
  double? settleTarget(double offset) {
    if (offset <= _settledWithin || offset >= range - _settledWithin) {
      return null;
    }
    return offset > range * _raiseShare ? range : 0;
  }

  double get _dockTop => height - RankingDock.actionHeight(bottomInset);

  /// Alto da linha [index] com a rolagem em zero.
  double _rowTop(List<PredictionRankingRow> rows, int index) =>
      restTop +
      RankingMetrics.sheetHeader +
      RankingRowsSliver.offsetOf(rows, index);

  /// A linha está inteira entre o cabeçalho da folha e a ação.
  bool isRowSeen(List<PredictionRankingRow> rows, int index, double offset) {
    final top = _rowTop(rows, index) - offset;
    final bottom = top + RankingRowsSliver.extentOf(rows[index]);
    final headerBottom = sheetTopAt(offset) + RankingMetrics.sheetHeader;
    return top >= headerBottom - _seenTolerance && bottom <= _dockTop;
  }

  /// Rolagem que deixa a linha no meio do espaço livre, com a folha em cima.
  double offsetToRow(List<PredictionRankingRow> rows, int index) {
    final bandTop = pinnedTop + RankingMetrics.sheetHeader;
    final rowHeight = RankingRowsSliver.extentOf(rows[index]);
    final centered = bandTop + (_dockTop - bandTop - rowHeight) / 2;
    return math.max(range, _rowTop(rows, index) - centered);
  }
}
