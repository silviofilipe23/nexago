import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../domain/predictions/duel/prediction_duel_view.dart';
import '../predictions_ranking/ranking_metrics.dart';
import '../predictions_ranking/ranking_sheet_frame.dart';
import 'duel_queue_frame.dart';
import 'duel_queue_game.dart';
import 'duel_results_filters.dart';
import 'duel_results_rows.dart';

/// Sobe a folha "Ver os N": todos os jogos abertos, por horário, com o filtro
/// de categoria. [list] muda com a folha aberta (filtro, palpite que chega).
///
/// Tocar num jogo ou na ação fecha a folha e só então chama [onGame].
Future<void> showDuelQueueSheet(
  BuildContext context, {
  required ValueListenable<PredictionDuelQueueList> list,
  required ValueChanged<String> onCategory,
  required ValueChanged<String> onGame,
}) => showRankingSheet(
  context,
  builder: (context) => ValueListenableBuilder<PredictionDuelQueueList>(
    valueListenable: list,
    builder: (context, list, _) => _QueueSheet(
      list: list,
      onCategory: onCategory,
      onGame: (matchId) =>
          closeRankingSheet(context, then: () => onGame(matchId)),
      onClose: () => closeRankingSheet(context),
    ),
  ),
);

class _QueueSheet extends StatelessWidget {
  const _QueueSheet({
    required this.list,
    required this.onCategory,
    required this.onGame,
    required this.onClose,
  });

  static const double _bodyBottom = 12;

  final PredictionDuelQueueList list;
  final ValueChanged<String> onCategory;
  final ValueChanged<String> onGame;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final target = list.actionMatchId;
    return DuelQueueFrame(
      heading: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RankingSheetTitle.sheet(list.title),
          const RankingSheetNote('Toque num jogo para ir até ele'),
        ],
      ),
      // "Todas" e uma categoria só dizem a mesma coisa.
      filters: list.filters.length > 2 ? _filters() : null,
      body: _groups(),
      action: DuelQueueAction(
        label: list.actionLabel,
        isPrimary: list.actionIsPrimary,
        onTap: target == null ? onClose : () => onGame(target),
      ),
    );
  }

  String get _selectedId =>
      list.filters
          .where((filter) => filter.isSelected)
          .map((filter) => filter.categoryId)
          .firstOrNull ??
      '';

  Widget _filters() => DuelFilterBar(
    selectedId: _selectedId,
    onSelect: onCategory,
    options: [
      for (final filter in list.filters)
        DuelFilterOption(
          id: filter.categoryId,
          label: filter.label,
          semanticLabel: filter.semanticLabel,
          count: filter.missing,
        ),
    ],
  );

  /// Trocar de categoria recomeça a lista do alto.
  Widget _groups() => SingleChildScrollView(
    key: ValueKey(_selectedId),
    padding: const EdgeInsets.fromLTRB(
      RankingMetrics.gutter - DuelPressableRow.bleed,
      0,
      RankingMetrics.gutter - DuelPressableRow.bleed,
      _bodyBottom,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final group in list.groups)
          DuelQueueGroup(group: group, onGame: onGame),
      ],
    ),
  );
}
