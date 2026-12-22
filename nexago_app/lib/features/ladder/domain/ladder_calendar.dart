import '../../../core/time/nexago_event_timezone.dart';

/// Prazos da rodada, no fuso de São Paulo (espelho de `roundWindow` em
/// `functions/src/ladder/ladder-calendar.ts`). Dia 1 = a segunda de início.
class LadderRoundWindow {
  const LadderRoundWindow({
    required this.startsAt,
    required this.proposalDeadline,
    required this.scheduleDeadline,
    required this.endsAt,
    required this.closesAt,
  });

  /// 00:00 do dia 1.
  final DateTime startsAt;

  /// Fim do dia 5: sem proposta, quem marca leva W.O. É também quando o 1º
  /// do grupo passa a poder fixar a data.
  final DateTime proposalDeadline;

  /// Fim do dia 7: quem não respondeu leva W.O. e o servidor fixa a data.
  final DateTime scheduleDeadline;

  /// Fim do último dia (00:00 da segunda seguinte).
  final DateTime endsAt;

  /// Fechamento automático: 12:00 da segunda seguinte.
  final DateTime closesAt;

  /// Dias 6 e 7: o 1º do grupo fixa uma das datas propostas.
  bool canFixAt(DateTime now) =>
      !now.isBefore(proposalDeadline) && now.isBefore(scheduleDeadline);
}

const int _closeHour = 12;

/// `null` quando [startDate] não é `AAAA-MM-DD`.
LadderRoundWindow? ladderRoundWindow(String startDate, int durationDays) {
  final start = _parseKey(startDate);
  if (start == null || durationDays <= 0) return null;
  DateTime dayStart(int day, {int hour = 0}) {
    final d = start.add(Duration(days: day - 1));
    return nexagoEventDateTime(
      year: d.year,
      month: d.month,
      day: d.day,
      hour: hour,
    );
  }

  return LadderRoundWindow(
    startsAt: dayStart(1),
    proposalDeadline: dayStart(6),
    scheduleDeadline: dayStart(8),
    endsAt: dayStart(durationDays + 1),
    closesAt: dayStart(durationDays + 1, hour: _closeHour),
  );
}

/// Janela da rodada [round], contada a partir da 1ª ([firstStartDate]).
LadderRoundWindow? ladderStageWindow(
  String firstStartDate,
  int durationDays,
  int round,
) {
  final first = _parseKey(firstStartDate);
  if (first == null || durationDays <= 0) return null;
  final start = first.add(Duration(days: (round - 1) * durationDays));
  return ladderRoundWindow(
    start.toIso8601String().substring(0, 10),
    durationDays,
  );
}

/// Data-calendário em UTC ao meio-dia (aritmética de dias sem fuso).
DateTime? _parseKey(String key) {
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(key.trim());
  if (match == null) return null;
  final y = int.parse(match.group(1)!);
  final m = int.parse(match.group(2)!);
  final d = int.parse(match.group(3)!);
  final date = DateTime.utc(y, m, d, 12);
  if (date.year != y || date.month != m || date.day != d) return null;
  return date;
}
