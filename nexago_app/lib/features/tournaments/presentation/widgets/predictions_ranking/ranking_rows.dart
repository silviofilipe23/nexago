import 'package:flutter/material.dart';

import '../../../domain/predictions/ranking/prediction_ranking_view.dart';
import 'ranking_row_tile.dart';

/// As linhas da classificação, do 4º em diante. É um sliver.
///
/// A altura de cada linha é fixa por tipo: o corpo calcula por conta onde está
/// a linha de quem olha, sem precisar que ela esteja montada.
class RankingRowsSliver extends StatefulWidget {
  const RankingRowsSliver({
    super.key,
    required this.rows,
    required this.onOpenPerson,
    this.flashUserId,
  });

  static const double _rowHeight = 64;

  /// Três linhas de texto: cabem até a escala 1.3.
  static const double _tieRowHeight = 80;

  final List<PredictionRankingRow> rows;
  final ValueChanged<String> onOpenPerson;

  /// Linha que pisca uma vez (depois de a tela rolar até ela). Trocar o valor
  /// de nulo para um id dispara o clarão.
  final String? flashUserId;

  /// Altura de uma linha; elas são coladas. Não depende do texto.
  static double extentOf(PredictionRankingRow row) =>
      row.tieNote == null ? _rowHeight : _tieRowHeight;

  /// Distância do começo do sliver até o alto da linha [index].
  static double offsetOf(List<PredictionRankingRow> rows, int index) {
    var offset = 0.0;
    for (var i = 0; i < index && i < rows.length; i++) {
      offset += extentOf(rows[i]);
    }
    return offset;
  }

  @override
  State<RankingRowsSliver> createState() => _RankingRowsSliverState();
}

class _RankingRowsSliverState extends State<RankingRowsSliver> {
  /// Clarão pedido e ainda não mostrado: a linha pode só entrar na tela
  /// depois, e ao sair e voltar não deve piscar de novo.
  String? _pendingFlash;

  @override
  void didUpdateWidget(RankingRowsSliver oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.flashUserId != oldWidget.flashUserId) {
      _pendingFlash = widget.flashUserId;
    }
  }

  bool _takeFlash(String userId) {
    if (_pendingFlash != userId) return false;
    _pendingFlash = null;
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final rows = widget.rows;
    return SliverVariedExtentList(
      itemExtentBuilder: (index, _) =>
          index < rows.length ? RankingRowsSliver.extentOf(rows[index]) : null,
      delegate: _RowsDelegate(
        _buildRow,
        childCount: rows.length,
        total: RankingRowsSliver.offsetOf(rows, rows.length),
      ),
    );
  }

  Widget _buildRow(BuildContext context, int index) {
    final row = widget.rows[index];
    final userId = row.person.userId;
    return RankingRowTile(
      key: ValueKey(userId),
      row: row,
      onTap: () => widget.onOpenPerson(userId),
      takeFlash: () => _takeFlash(userId),
    );
  }
}

/// A altura total é conhecida: sem isto a rolagem a estima pela média das
/// linhas montadas, e a linha mais alta do empate torce a conta.
class _RowsDelegate extends SliverChildBuilderDelegate {
  const _RowsDelegate(
    super.builder, {
    required super.childCount,
    required this.total,
  });

  final double total;

  @override
  double? estimateMaxScrollOffset(
    int firstIndex,
    int lastIndex,
    double leadingScrollOffset,
    double trailingScrollOffset,
  ) => total;
}
