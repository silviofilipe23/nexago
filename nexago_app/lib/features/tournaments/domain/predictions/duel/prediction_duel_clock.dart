import 'package:flutter/foundation.dart';

import '../../../../../core/time/nexago_event_timezone.dart';
import '../../tournament_match.dart';
import 'prediction_duel_source.dart';

/// Fala o horário previsto no fuso do evento, como o resto do app.
///
/// Com jogos abertos em mais de um dia, "09:00" sozinho juntaria o sábado com
/// o domingo: aí o dia vem junto ("dom 09:00").
@immutable
class PredictionDuelClock {
  const PredictionDuelClock({required this.showsDay});

  factory PredictionDuelClock.of(PredictionDuelSource source) {
    final days = {
      for (final card in source.openCards)
        if (minuteOf(card.match) case final at?)
          DateTime(at.year, at.month, at.day),
    };
    return PredictionDuelClock(showsDay: days.length > 1);
  }

  static const _weekdays = ['seg', 'ter', 'qua', 'qui', 'sex', 'sáb', 'dom'];

  final bool showsDay;

  /// O horário previsto, no fuso do evento e sem segundos: a chave dos grupos por horário.
  static DateTime? minuteOf(TournamentMatch match) {
    final instant = match.scheduleTime;
    if (instant == null) return null;
    final at = toNexagoEventLocal(instant);
    return DateTime(at.year, at.month, at.day, at.hour, at.minute);
  }

  /// "15:40" ou "dom 15:40".
  String label(DateTime minute) {
    final time = '${_twoDigits(minute.hour)}:${_twoDigits(minute.minute)}';
    return showsDay ? '${_weekdays[minute.weekday - 1]} $time' : time;
  }

  /// Nulo sem horário marcado.
  String? labelOf(TournamentMatch match) => switch (minuteOf(match)) {
    final minute? => label(minute),
    null => null,
  };

  static String _twoDigits(int value) => value.toString().padLeft(2, '0');
}

/// Os jogos de um mesmo horário previsto; [at] nulo é "sem horário".
typedef PredictionDuelSlot = ({DateTime? at, List<PredictionDuelCard> cards});

/// Agrupa por horário, do primeiro ao último, com os sem horário no fim. Dentro
/// do grupo vale a ordem recebida.
List<PredictionDuelSlot> duelSlotsOf(List<PredictionDuelCard> cards) {
  final byMinute = <DateTime?, List<PredictionDuelCard>>{};
  for (final card in cards) {
    byMinute
        .putIfAbsent(PredictionDuelClock.minuteOf(card.match), () => [])
        .add(card);
  }
  final minutes = byMinute.keys.nonNulls.toList()..sort();
  return [
    for (final minute in minutes) (at: minute, cards: byMinute[minute]!),
    if (byMinute[null] case final undated?) (at: null, cards: undated),
  ];
}
