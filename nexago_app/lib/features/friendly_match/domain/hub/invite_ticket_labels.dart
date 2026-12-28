import 'package:intl/intl.dart';

/// Dias, horas e contagens do bilhete, sempre em hora local.

const _locale = 'pt_BR';

/// Até quantos dias de distância o dia da semana basta para se localizar.
const _maxNamedDays = 6;

String _format(String pattern, DateTime at) =>
    DateFormat(pattern, _locale).format(at.toLocal()).replaceAll('.', '');

/// Dias de calendário entre hoje e [at]. Em UTC, para o horário de verão não
/// encurtar um dia.
int _daysAhead(DateTime at, DateTime now) {
  final day = at.toLocal();
  final today = now.toLocal();
  return DateTime.utc(day.year, day.month, day.day)
      .difference(DateTime.utc(today.year, today.month, today.day))
      .inDays;
}

/// "18:00".
String inviteTicketTime(DateTime at) => _format('HH:mm', at);

/// "sáb, 26 dez".
String inviteTicketDate(DateTime at) => _format('EEE, d MMM', at);

/// "sáb".
String inviteTicketWeekday(DateTime at) => _format('EEE', at);

/// "26".
String inviteTicketDayNumber(DateTime at) => _format('d', at);

/// "dez".
String inviteTicketMonth(DateTime at) => _format('MMM', at);

/// "12 jan".
String _dayAndMonth(DateTime at) => _format('d MMM', at);

/// Dia do canhoto: "Hoje", "Amanhã", "Ontem", "Terça" (a menos de uma semana,
/// para a frente ou para trás) ou "12 jan".
String inviteTicketDay(DateTime at, DateTime now) {
  final days = _daysAhead(at, now);
  return switch (days) {
    -1 => 'Ontem',
    0 => 'Hoje',
    1 => 'Amanhã',
    >= -_maxNamedDays && <= _maxNamedDays => _weekdayName(at),
    _ => _dayAndMonth(at),
  };
}

/// "Terça", "Sábado": sem "-feira" e com maiúscula.
String _weekdayName(DateTime at) {
  final name = _format('EEEE', at).split('-').first;
  return '${name[0].toUpperCase()}${name.substring(1)}';
}

/// Prazo depois de "Responda até": "17:00" (hoje), "amanhã, 07:00",
/// "ter, 19:30" ou "12 jan, 19:30".
String inviteTicketDeadline(DateTime at, DateTime now) {
  final time = inviteTicketTime(at);
  return switch (_daysAhead(at, now)) {
    0 => time,
    1 => 'amanhã, $time',
    > 1 && <= _maxNamedDays => '${inviteTicketWeekday(at)}, $time',
    _ => '${_dayAndMonth(at)}, $time',
  };
}

/// Dia do horário alternativo, no meio da frase: "hoje", "dom", "12 jan".
/// Amanhã também sai pelo dia da semana, que casa com a data do canhoto.
String inviteTicketShortDay(DateTime at, DateTime now) {
  return switch (_daysAhead(at, now)) {
    0 => 'hoje',
    > 0 && <= _maxNamedDays => inviteTicketWeekday(at),
    _ => _dayAndMonth(at),
  };
}

/// "2h20", "2h05", "6h" ou "45 min". Menos de um minuto conta como um: a
/// tela nunca diz "0 min" para algo que ainda não aconteceu.
String inviteTicketDuration(Duration left) {
  final hours = left.inHours;
  final minutes = left.inMinutes.remainder(Duration.minutesPerHour);
  if (hours == 0) return '${minutes < 1 ? 1 : minutes} min';
  if (minutes == 0) return '${hours}h';
  return '${hours}h${minutes.toString().padLeft(2, '0')}';
}

/// "restam 2h20", "restam 45 min", "resta 1h".
String inviteTicketTimeLeft(Duration left) {
  final duration = inviteTicketDuration(left);
  final isSingular = duration == '1h' || duration == '1 min';
  return '${isSingular ? 'resta' : 'restam'} $duration';
}
