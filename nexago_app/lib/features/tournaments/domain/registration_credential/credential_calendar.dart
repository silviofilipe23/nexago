import 'credential_models.dart';

const Duration _matchLength = Duration(hours: 1);
const Duration _eventOffset = Duration(hours: 3);

/// O evento pronto para salvar no calendário: o jogo, se ele tem horário; senão
/// os dias do torneio. Nulo sem data.
Uri? credentialCalendarUri(RegistrationCredential c) {
  final start = c.start;
  final at = c.match?.at;
  if (start == null && at == null) return null;
  final String dates;
  if (at != null) {
    dates = '${_instant(at)}/${_instant(at.add(_matchLength))}';
  } else {
    final last = c.end ?? start!;
    // O último dia não entra na conta do calendário.
    final end = DateTime(last.year, last.month, last.day + 1);
    dates = '${_day(start!)}/${_day(end)}';
  }
  final place = [c.venue, c.city].where((t) => t.trim().isNotEmpty).join(', ');
  return Uri.https('calendar.google.com', '/calendar/render', {
    'action': 'TEMPLATE',
    'text': c.tournamentName,
    'dates': dates,
    'details': c.categoryName,
    if (place.isNotEmpty) 'location': place,
  });
}

String _two(int n) => n.toString().padLeft(2, '0');

String _day(DateTime d) => '${d.year}${_two(d.month)}${_two(d.day)}';

/// O horário do evento (Brasília) em UTC.
String _instant(DateTime wall) {
  final utc = DateTime.utc(
    wall.year,
    wall.month,
    wall.day,
    wall.hour,
    wall.minute,
  ).add(_eventOffset);
  return '${_day(utc)}T${_two(utc.hour)}${_two(utc.minute)}00Z';
}
