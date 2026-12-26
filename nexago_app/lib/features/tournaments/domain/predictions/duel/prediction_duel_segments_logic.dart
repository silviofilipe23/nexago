import 'prediction_duel_clock.dart';
import 'prediction_duel_reading.dart';
import 'prediction_duel_source.dart';
import 'prediction_duel_view.dart';

/// Até aqui, um segmento por jogo; acima, um por horário.
const int kMaxDuelSegments = 12;

List<PredictionDuelSegment> buildDuelSegments(
  PredictionDuelReading reading,
  List<PredictionDuelCard> queue, {
  required int currentIndex,
}) {
  if (queue.length <= kMaxDuelSegments) {
    return [
      for (final (index, card) in queue.indexed)
        _gameSegment(reading, card, isCurrent: index == currentIndex),
    ];
  }
  final current = queue[currentIndex];
  return [
    for (final slots in _merged(duelSlotsOf(queue)))
      _slotSegment(reading, slots, current),
  ];
}

PredictionDuelSegment _gameSegment(
  PredictionDuelReading reading,
  PredictionDuelCard card, {
  required bool isCurrent,
}) {
  final hasPick = reading.pickOf(card) != null;
  return PredictionDuelSegment(
    matchId: card.match.id,
    isCurrent: isCurrent,
    fill: hasPick ? 1 : 0,
    tone: card.match.isInProgress
        ? PredictionDuelSegmentTone.live
        : reading.isFinal(card)
        ? PredictionDuelSegmentTone.finalGame
        : PredictionDuelSegmentTone.plain,
    semanticLabel:
        '${reading.versus(card)}, '
        '${hasPick ? 'palpite dado' : 'falta palpite'}',
  );
}

/// Horários demais também não cabem na barra: junta vizinhos até caber.
List<List<PredictionDuelSlot>> _merged(List<PredictionDuelSlot> slots) {
  final size = (slots.length / kMaxDuelSegments).ceil();
  return [
    for (var from = 0; from < slots.length; from += size)
      slots.skip(from).take(size).toList(),
  ];
}

PredictionDuelSegment _slotSegment(
  PredictionDuelReading reading,
  List<PredictionDuelSlot> slots,
  PredictionDuelCard current,
) {
  final cards = [for (final slot in slots) ...slot.cards];
  final picked = cards.where((card) => reading.pickOf(card) != null).length;
  final target = cards.firstWhere(
    (card) => reading.pickOf(card) == null,
    orElse: () => cards.first,
  );
  return PredictionDuelSegment(
    matchId: target.match.id,
    isCurrent: cards.any((card) => card.match.id == current.match.id),
    fill: picked / cards.length,
    tone: PredictionDuelSegmentTone.plain,
    semanticLabel:
        '${_slotsLabel(reading.clock, slots)}, '
        '$picked de ${cards.length} com palpite',
  );
}

/// "Jogos das 15:40", "Jogos das 15:40 às 16:20", "Jogos sem horário".
String _slotsLabel(PredictionDuelClock clock, List<PredictionDuelSlot> slots) {
  final first = slots.first.at;
  final last = slots.last.at;
  if (first == null) return 'Jogos sem horário';
  final (from, to) = clock.showsDay ? ('de', 'a') : ('das', 'às');
  final start = 'Jogos $from ${clock.label(first)}';
  if (slots.length == 1) return start;
  return last == null ? '$start em diante' : '$start $to ${clock.label(last)}';
}
