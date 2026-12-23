/// Quando a categoria começa, em texto. A parede do evento é sempre São Paulo,
/// como nas partidas (`matchTimeLabelForCard`).
library;

import 'package:intl/intl.dart';

import '../../../core/time/nexago_event_timezone.dart';
import 'focus/focus_views_logic.dart';
import 'tournament_detail_logic.dart';

const Duration _almostNow = Duration(minutes: 1);

/// "Sáb, 16/01 · 09:30" e os pedaços dela.
typedef PosterStart = ({
  String label,
  String short,
  String weekday,
  String date,
  String time,
});

final RegExp _startSeparators = RegExp(', | · ');

PosterStart posterStartOf(DateTime startsAt) {
  final label = formatCategoryStartsAt(toNexagoEventLocal(startsAt));
  final [weekday, date, time] = label.split(_startSeparators);
  return (
    label: label,
    short: '$weekday $time',
    weekday: weekday,
    date: date,
    time: time,
  );
}

/// "domingo", "segunda-feira".
String posterFullWeekday(DateTime startsAt) =>
    DateFormat('EEEE', 'pt_BR').format(toNexagoEventLocal(startsAt));

/// Quantos dias de calendário faltam para [startsAt] (negativo = já passou).
int posterDaysUntil(DateTime startsAt, DateTime now) {
  final day = toNexagoEventLocal(startsAt);
  final today = toNexagoEventLocal(now);
  return DateTime.utc(
    day.year,
    day.month,
    day.day,
  ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
}

/// "agora", "em 20 min", "em 2h20", para um [startsAt] ainda por vir.
String posterWaitLabel(DateTime startsAt, DateTime now) =>
    startsAt.difference(now) <= _almostNow
    ? 'agora'
    : countdownLabelOf(startsAt, now)!.replaceFirst('começa ', '');
