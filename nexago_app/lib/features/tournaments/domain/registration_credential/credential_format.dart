import '../../../../core/formatting/app_currency_format.dart';

const List<String> _weekdays = [
  'Seg',
  'Ter',
  'Qua',
  'Qui',
  'Sex',
  'Sáb',
  'Dom',
];
const List<String> _months = [
  'Jan', 'Fev', 'Mar', 'Abr', 'Mai', 'Jun', //
  'Jul', 'Ago', 'Set', 'Out', 'Nov', 'Dez',
];

/// "16 Jan".
String credentialDay(DateTime date) => '${date.day} ${_months[date.month - 1]}';

/// "Sáb 16 Jan".
String credentialWeekday(DateTime date) =>
    '${_weekdays[date.weekday - 1]} ${credentialDay(date)}';

/// "08:40".
String credentialTime(DateTime date) =>
    '${date.hour.toString().padLeft(2, '0')}:'
    '${date.minute.toString().padLeft(2, '0')}';

/// Os dias e o mês em separado: "16–17" e "Jan"; de um mês para o outro, os
/// dias levam o mês junto e a segunda parte fica vazia.
(String days, String month) credentialRange(DateTime start, DateTime? end) {
  final month = _months[start.month - 1];
  if (end == null || !_isAfterDay(end, start)) return ('${start.day}', month);
  if (end.month == start.month && end.year == start.year) {
    return ('${start.day}–${end.day}', month);
  }
  return ('${credentialDay(start)} – ${credentialDay(end)}', '');
}

/// Dias de calendário de [from] até [to].
int credentialDaysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

bool _isAfterDay(DateTime a, DateTime b) => credentialDaysBetween(b, a) > 0;

/// "R$ 90,00", com espaço que não quebra.
String credentialMoney(double reais) =>
    formatBRL(reais).replaceAll(' ', '\u00A0');

/// "R$", "90" e ",00", para o valor em destaque.
(String symbol, String whole, String cents) credentialMoneyParts(double reais) {
  final digits = credentialMoney(reais).replaceAll(RegExp(r'[^\d.,]'), '');
  final comma = digits.lastIndexOf(',');
  return comma < 0
      ? (r'R$', digits, '')
      : (r'R$', digits.substring(0, comma), digits.substring(comma));
}

/// "Mari, Bia e Téo".
String credentialList(List<String> names) => names.length < 2
    ? names.join()
    : '${names.sublist(0, names.length - 1).join(', ')} e ${names.last}';
