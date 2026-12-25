import 'package:intl/intl.dart';

import '../../../../core/time/nexago_event_timezone.dart';
import 'focus_views_logic.dart';

/// O que o canhoto do passe mostra: o número grande e a legenda embaixo.
class FocusCountdownFace {
  const FocusCountdownFace({
    required this.value,
    required this.caption,
    required this.isNumeric,
  });

  /// "42:18", "30 min", "09:00" ou "A definir".
  final String value;
  final String caption;

  /// [value] é relógio ou duração (vai em mono), não uma palavra.
  final bool isNumeric;
}

/// Relógio até o jogo; no dia de véspera para trás, o horário.
///
/// A mais de um dia a contagem não ajuda ninguém ("72:10:05"): o que o atleta
/// quer saber é quando. Passado o horário vira atraso, como em
/// [countdownLabelOf].
FocusCountdownFace focusCountdownFaceOf(DateTime? schedule, DateTime now) {
  if (schedule == null) {
    return const FocusCountdownFace(
      value: 'A definir',
      caption: 'a mesa ainda não marcou o horário',
      isNumeric: false,
    );
  }
  final at = toNexagoEventLocal(schedule);
  final today = toNexagoEventLocal(now);
  final time = DateFormat('HH:mm', 'pt_BR').format(at);
  final days = DateTime.utc(
    at.year,
    at.month,
    at.day,
  ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;

  if (schedule.difference(now) >= const Duration(hours: 24)) {
    final date = DateFormat('EEEE, dd/MM', 'pt_BR').format(at);
    return FocusCountdownFace(value: time, caption: date, isNumeric: true);
  }
  final clock = countdownClockOf(schedule, now);
  if (clock != null) {
    return FocusCountdownFace(
      value: clock,
      caption: days == 1 ? 'começa amanhã às $time' : 'começa às $time',
      isNumeric: true,
    );
  }
  final late = countdownLabelOf(schedule, now) ?? '';
  if (!late.startsWith('atrasada ')) {
    return FocusCountdownFace(
      value: 'Agora',
      caption: 'marcada para $time',
      isNumeric: false,
    );
  }
  return FocusCountdownFace(
    value: late.substring('atrasada '.length),
    caption: days < 0
        ? 'atrasada · era ${DateFormat('dd/MM', 'pt_BR').format(at)} às $time'
        : 'atrasada · era às $time',
    isNumeric: true,
  );
}
