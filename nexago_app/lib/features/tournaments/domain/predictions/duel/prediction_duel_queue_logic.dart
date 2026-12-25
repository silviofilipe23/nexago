import '../ranking/prediction_ranking_words.dart' show countLabel;
import 'prediction_duel_clock.dart';
import 'prediction_duel_reading.dart';
import 'prediction_duel_session.dart';
import 'prediction_duel_source.dart';
import 'prediction_duel_view.dart';

/// A folha "Ver os N": os jogos abertos da categoria em cena, por horário.
PredictionDuelQueueList buildDuelQueueList(
  PredictionDuelReading reading,
  PredictionDuelSession session,
) {
  final categoryId = session.categoryId;
  final open = [
    for (final card in reading.source.openCards)
      if (categoryId.isEmpty || card.match.categoryId == categoryId) card,
  ];
  final missing = reading.missingIn(categoryId).length;
  return PredictionDuelQueueList(
    title: _titleOf(open: open.length, missing: missing),
    filters: _filtersOf(reading, session),
    groups: [
      for (final slot in duelSlotsOf(open))
        PredictionDuelQueueGroup(
          label: switch (slot.at) {
            final at? => 'Previsto ${reading.clock.label(at)}',
            null => 'Horário a definir',
          },
          games: [for (final card in slot.cards) _gameOf(reading, card)],
        ),
    ],
    actionLabel: switch (missing) {
      0 => 'Voltar ao palco',
      1 => 'Dar o palpite que falta',
      _ => 'Dar os $missing que faltam',
    },
    actionIsPrimary: missing > 0,
    actionMatchId: _firstMissingId(reading, session),
  );
}

String _titleOf({required int open, required int missing}) {
  if (open == 0) return 'Nenhum jogo aberto';
  if (missing == 0) return countLabel(open, 'jogo aberto', 'jogos abertos');
  return '${missing == 1 ? 'Falta' : 'Faltam'} $missing de $open';
}

/// O primeiro que falta na ordem do palco, e não na da lista.
String? _firstMissingId(
  PredictionDuelReading reading,
  PredictionDuelSession session,
) => session
    .queue(reading.source, reading.picks)
    .where((card) => isDuelMissing(card, reading.picks))
    .firstOrNull
    ?.match
    .id;

/// Vazio com uma categoria só: não há o que filtrar.
List<PredictionDuelQueueFilter> _filtersOf(
  PredictionDuelReading reading,
  PredictionDuelSession session,
) {
  final categories = reading.categoriesOf(reading.source.openCards);
  if (categories.length < 2) return const [];
  PredictionDuelQueueFilter filter(String id, String label, String spoken) {
    final missing = reading.missingIn(id).length;
    final status = switch (missing) {
      0 => 'em dia',
      1 => 'falta 1',
      _ => 'faltam $missing',
    };
    return PredictionDuelQueueFilter(
      categoryId: id,
      label: label,
      missing: missing,
      isSelected: id == session.categoryId,
      semanticLabel: '$spoken, $status',
    );
  }

  return [
    filter('', 'Todas', 'Todas as categorias'),
    for (final category in categories)
      filter(category.id, category.name, category.name),
  ];
}

PredictionDuelQueueGame _gameOf(
  PredictionDuelReading reading,
  PredictionDuelCard card,
) {
  final pick = reading.pickOf(card);
  final isFinal = reading.isFinal(card);
  return PredictionDuelQueueGame(
    matchId: card.match.id,
    nameA: reading.name(card, PredictionDuelSide.a),
    nameB: reading.name(card, PredictionDuelSide.b),
    pick: pick,
    phaseLabel: reading.phaseAndCategory(card),
    status: pick != null
        ? PredictionDuelQueueStatus.picked
        : isFinal
        ? PredictionDuelQueueStatus.missingFinal
        : PredictionDuelQueueStatus.missing,
    statusLabel: pick != null
        ? 'Palpitado'
        : isFinal
        ? 'Falta, vale ${reading.worth(card)}'
        : 'Falta',
    semanticLabel:
        '${reading.versus(card)}, '
        '${pick == null ? 'falta palpite' : 'seu palpite é ${reading.name(card, pick)}'}',
  );
}
