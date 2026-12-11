import 'arena_club_session.dart';
import 'arena_detail_play_logic.dart';
import 'club_discovery_filters.dart';

/// Regras e rótulos da tela "Clubinhos abertos" (`/clubinhos`).

const _weekdays = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];

/// Abaixo disso as vagas ficam em laranja: "corre que está acabando".
const int clubFewSpotsThreshold = 4;

/// Status de inscrição que seguram a vaga do atleta na lista.
const _activeParticipantStatuses = {'confirmed', 'pending_payment'};

String _dayMonth(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

DateTime _dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

/// Um chip do filtro por dia. [dayKey] nulo é "Todos".
class ClubDayOption {
  const ClubDayOption({
    required this.dayKey,
    required this.label,
    required this.wideLabel,
  });

  final String? dayKey;

  /// Celular: "Hoje", "Sáb 12/12".
  final String label;

  /// Tablet: "Hoje · Sex", "Sáb 12/12".
  final String wideLabel;
}

/// "2026-12-12": a chave do dia da sessão, igual ao campo `date`.
String? clubSessionDayKey(ArenaClubSession session) {
  final day = session.dateOnly;
  if (day == null) return null;
  return '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';
}

/// "Todos" e um chip por dia que tem clubinho, em ordem.
List<ClubDayOption> buildClubDayOptions(
  Iterable<ArenaClubSession> sessions, {
  required DateTime now,
}) {
  final today = _dayOf(now);
  final days = <String, DateTime>{};
  for (final s in sessions) {
    final key = clubSessionDayKey(s);
    final day = s.dateOnly;
    if (key != null && day != null) days[key] = day;
  }
  final sorted = days.entries.toList()
    ..sort((a, b) => a.value.compareTo(b.value));
  return [
    const ClubDayOption(dayKey: null, label: 'Todos', wideLabel: 'Todos'),
    for (final e in sorted)
      if (e.value == today)
        ClubDayOption(
          dayKey: e.key,
          label: 'Hoje',
          wideLabel: 'Hoje · ${_weekdays[e.value.weekday - 1]}',
        )
      else
        ClubDayOption(
          dayKey: e.key,
          label: '${_weekdays[e.value.weekday - 1]} ${_dayMonth(e.value)}',
          wideLabel: '${_weekdays[e.value.weekday - 1]} ${_dayMonth(e.value)}',
        ),
  ];
}

/// Aplica o dia e os demais filtros da tela. [dayKey] nulo é "Todos".
List<ArenaClubSession> filterClubSessions(
  Iterable<ArenaClubSession> sessions, {
  String? dayKey,
  ClubDiscoveryFilters filters = ClubDiscoveryFilters.none,
  Map<String, double>? distancesKm,
}) =>
    [
      for (final s in sessions)
        if ((dayKey == null || clubSessionDayKey(s) == dayKey) &&
            filters.matches(s, distancesKm: distancesKm))
          s,
    ];

/// Arenas com clubinho na lista, sem repetir, em ordem alfabética.
List<({String id, String name})> clubSessionArenas(
  Iterable<ArenaClubSession> sessions,
) {
  final byId = <String, String>{};
  for (final s in sessions) {
    byId.putIfAbsent(s.arenaId, () => s.arenaName);
  }
  final list = [
    for (final e in byId.entries) (id: e.key, name: e.value),
  ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return list;
}

/// "Hoje · 19h às 22h" ou "Sáb 12/12 · 9h às 13h".
String clubDiscoveryWhenLabel(ArenaClubSession session,
    {required DateTime now}) {
  final day = session.dateOnly;
  if (day == null || day != _dayOf(now)) return clubSessionWhenLabel(session);
  return 'Hoje · ${clubHourLabel(session.startTime)} às '
      '${clubHourLabel(session.endTime)}';
}

int? _minutesOf(String hhmm) {
  final parts = hhmm.trim().split(':');
  if (parts.length < 2) return null;
  final h = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  if (h == null || m == null) return null;
  return h * 60 + m;
}

/// "4h de jogo", "1h30 de jogo". Sem horário legível (ou virando a noite
/// errado), nulo.
String? clubSessionDurationLabel(ArenaClubSession session) {
  final start = _minutesOf(session.startTime);
  final end = _minutesOf(session.endTime);
  if (start == null || end == null) return null;
  var minutes = end - start;
  if (minutes < 0) minutes += 24 * 60;
  if (minutes <= 0) return null;
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '${m}min de jogo';
  if (m == 0) return '${h}h de jogo';
  return '${h}h${m.toString().padLeft(2, '0')} de jogo';
}

/// "4 quadras", "1 quadra". Sem quadra informada, nulo.
String? clubSessionCourtsLabel(ArenaClubSession session) {
  final count = session.courtIds.isNotEmpty
      ? session.courtIds.length
      : session.courtNames.length;
  if (count <= 0) return null;
  return count == 1 ? '1 quadra' : '$count quadras';
}

/// Quem já segura vaga (confirmados + PIX pendente).
int clubSessionTakenSpots(ArenaClubSession session) =>
    session.confirmedCount + session.pendingCount;

/// "12/24 inscritos" (celular).
String clubSessionEnrolledLabel(ArenaClubSession session) =>
    '${clubSessionTakenSpots(session)}/${session.capacity} inscritos';

/// "12/24 atletas na lista" (tablet).
String clubSessionListLabel(ArenaClubSession session) =>
    '${clubSessionTakenSpots(session)}/${session.capacity} atletas na lista';

/// Poucas vagas: o selo vira laranja.
bool clubSessionHasFewSpots(ArenaClubSession session) =>
    !session.isFull && session.spotsLeft <= clubFewSpotsThreshold;

/// "4 sessões disponíveis", "1 sessão disponível".
String clubSessionsCountLabel(int count) =>
    count == 1 ? '1 sessão disponível' : '$count sessões disponíveis';

/// Sessões em que o atleta já está na lista (confirmado ou pagando).
Set<String> activeClubSessionIds(Iterable<ClubParticipant> participations) => {
      for (final p in participations)
        if (_activeParticipantStatuses.contains(p.status)) p.sessionId,
    };

/// Até [max] participantes ativos para os rostos do card, com foto primeiro
/// (na ordem de entrada).
List<ClubParticipant> clubListFaces(
  Iterable<ClubParticipant> participants, {
  int max = 3,
}) {
  final active = [
    for (final p in participants)
      if (_activeParticipantStatuses.contains(p.status)) p,
  ];
  bool hasPhoto(ClubParticipant p) =>
      (p.athletePhotoUrl?.trim() ?? '').isNotEmpty;
  final ordered = [
    ...active.where(hasPhoto),
    ...active.where((p) => !hasPhoto(p)),
  ];
  return ordered.take(max).toList();
}
