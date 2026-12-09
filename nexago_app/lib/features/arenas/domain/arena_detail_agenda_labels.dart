import 'package:intl/intl.dart';

/// Rótulos da agenda do perfil da arena (aba Reservar).

final _weekdayFmt = DateFormat('EEE', 'pt_BR');
final _dayMonthFmt = DateFormat('d MMM', 'pt_BR');

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String _capitalize(String s) =>
    s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

/// "qui." → "Qui".
String _weekday(DateTime day) =>
    _capitalize(_weekdayFmt.format(day).replaceAll('.', ''));

/// Linha de cima do dia na faixa: "Hoje" ou o dia da semana ("Qui").
String agendaDayChipLabel(DateTime day, DateTime today) =>
    _sameDay(day, today) ? 'Hoje' : _weekday(day);

/// Linha de baixo do dia na faixa: o dia do mês com dois dígitos ("09").
String agendaDayChipNumber(DateTime day) => day.day.toString().padLeft(2, '0');

/// Dia do horário escolhido, na barra "Reservar": "Hoje", "Amanhã" ou
/// "Qui, 10 dez".
String agendaSelectionDayLabel(DateTime day, DateTime today) {
  if (_sameDay(day, today)) return 'Hoje';
  if (_sameDay(day, today.add(const Duration(days: 1)))) return 'Amanhã';
  return '${_weekday(day)}, ${_dayMonthFmt.format(day).replaceAll('.', '')}';
}

/// Duração no seletor: 60 → "1h", 90 → "1h30", 30 → "30min".
String agendaDurationLabel(int minutes) {
  final m = minutes < 0 ? 0 : minutes;
  final h = m ~/ 60;
  final rest = m % 60;
  if (h == 0) return '${rest}min';
  if (rest == 0) return '${h}h';
  return '${h}h${rest.toString().padLeft(2, '0')}';
}
