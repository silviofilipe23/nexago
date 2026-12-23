/// Datas e lugares do detalhe da liga.
library;

import 'package:intl/intl.dart';

import '../discovery_spotlight_format.dart';
import '../tournament_discovery_labels.dart';
import '../tournament_discovery_models.dart';
import '../tournament_listing_status.dart';

/// O que o mapper grava quando o documento não tem local ou cidade.
const String _unknownVenue = 'Local a confirmar';
const String _unknownCity = 'Cidade a confirmar';

/// Acima disso os dias da semana dão a volta e não dizem nada.
const int _maxWeekdaySpan = 7;

/// Primeiro e último dia, no calendário.
typedef LeagueDays = ({DateTime first, DateTime last});

LeagueDays leagueDays(DateTime start, DateTime? end) {
  final first = tournamentEventDateLocal(start);
  final last = tournamentEventDateLocal(end ?? start);
  return (first: first, last: last.isBefore(first) ? first : last);
}

/// Dias de calendário, imune a horário de verão.
int leagueDaysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

int _countOf(LeagueDays days) => leagueDaysBetween(days.first, days.last) + 1;

/// "16 e 17 jan", "16 jan", "30 jan a 2 fev".
String leagueDayRange(LeagueDays days) {
  final (:first, :last) = days;
  final count = _countOf(days);
  final lastLabel = '${last.day} ${tournamentShortMonth(last.month)}';
  if (count == 1) return lastLabel;
  if (first.month != last.month || first.year != last.year) {
    return '${first.day} ${tournamentShortMonth(first.month)} a $lastLabel';
  }
  return '${first.day} ${count == 2 ? 'e' : 'a'} $lastLabel';
}

/// "16 e 17 jan 2027, sáb e dom".
String leagueDateLine(LeagueDays days) => [
  '${leagueDayRange(days)} ${days.last.year}',
  _weekdays(days),
].where((part) => part.isNotEmpty).join(', ');

String _weekdays(LeagueDays days) {
  final count = _countOf(days);
  if (count > _maxWeekdaySpan) return '';
  final first = _weekday(days.first);
  if (count == 1) return first;
  return '$first ${count == 2 ? 'e' : 'a'} ${_weekday(days.last)}';
}

String _weekday(DateTime day) =>
    DateFormat('EEE', 'pt_BR').format(day).replaceAll('.', '').toLowerCase();

/// "ago".
String leagueShortMonth(DateTime instant) =>
    tournamentShortMonth(tournamentEventDateLocal(instant).month);

/// "março".
String leagueMonthName(DateTime instant) => DateFormat(
  'MMMM',
  'pt_BR',
).format(tournamentEventDateLocal(instant)).toLowerCase();

/// "Janeiro de 2027".
String leagueMonthAndYear(DateTime instant) {
  final month = leagueMonthName(instant);
  final year = tournamentEventDateLocal(instant).year;
  return '${month[0].toUpperCase()}${month.substring(1)} de $year';
}

String? leagueVenueOf(DiscoveryTournament tournament) {
  final venue = blankToNull(tournament.location);
  return venue == _unknownVenue ? null : venue;
}

/// "Arena Areia Viva, Goiânia".
String leaguePlaceLine(DiscoveryTournament tournament) {
  final city = blankToNull(tournament.city);
  final parts = [
    ?leagueVenueOf(tournament),
    if (city != null && city != _unknownCity) city,
  ];
  return parts.isEmpty ? _unknownVenue : parts.join(', ');
}
