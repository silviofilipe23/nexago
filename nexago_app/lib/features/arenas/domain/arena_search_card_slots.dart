import 'arena_slot.dart';

/// Quantos horários o card da arena na busca mostra, no máximo.
const int arenaSearchCardSlotsMax = 8;

/// Horários do card da arena na busca (mapa e lista): a partir do horário
/// escolhido para a arena ([picked], o mais perto do que o atleta pediu),
/// em ordem, um por início. No horário escolhido vale a quadra dele; nos
/// outros, a primeira quadra de [available] que tem o horário livre.
///
/// [available] são os horários livres e ainda por vir do dia, de todas as
/// quadras. Sem [picked], a arena não tem horário e a lista sai vazia.
List<ArenaSlot> arenaSearchCardSlots({
  required List<ArenaSlot> available,
  required ArenaSlot? picked,
  int max = arenaSearchCardSlotsMax,
}) {
  if (picked == null || max <= 0) return const [];
  final from = _minutes(picked.startTime);
  final byStart = <String, ArenaSlot>{picked.startTime: picked};
  for (final slot in available) {
    if (_minutes(slot.startTime) < from) continue;
    byStart.putIfAbsent(slot.startTime, () => slot);
  }
  final ordered = byStart.values.toList()
    ..sort((a, b) => _minutes(a.startTime).compareTo(_minutes(b.startTime)));
  return List.unmodifiable(ordered.take(max));
}

int _minutes(String hhmm) {
  final parts = hhmm.split(':');
  final h = int.tryParse(parts.first) ?? 0;
  final m = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
  return h * 60 + m;
}
