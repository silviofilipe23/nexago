import '../../../core/time/nexago_event_timezone.dart';
import '../../organizer_public_profile/domain/organizer_public_profile_logic.dart';
import '../../tournaments/domain/tournament_detail_model.dart';
import 'arena_club_session.dart';

/// Rótulos da aba Jogar do perfil da arena.

const _weekdays = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];

String _dayMonth(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

/// "19:00" → "19h"; "19:30" → "19h30". Fora do formato, devolve como veio.
String clubHourLabel(String hhmm) {
  final parts = hhmm.trim().split(':');
  if (parts.length < 2) return hhmm.trim();
  final h = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  if (h == null || m == null) return hhmm.trim();
  return m == 0 ? '${h}h' : '${h}h${m.toString().padLeft(2, '0')}';
}

/// "Qui 10/12 · 19h às 21h". Sem data legível, só o horário.
String clubSessionWhenLabel(ArenaClubSession session) {
  final time =
      '${clubHourLabel(session.startTime)} às ${clubHourLabel(session.endTime)}';
  final day = session.dateOnly;
  if (day == null) return time;
  return '${_weekdays[day.weekday - 1]} ${_dayMonth(day)} · $time';
}

/// "4 vagas", "1 vaga" ou "Lista cheia".
String clubSessionSpotsLabel(ArenaClubSession session) {
  if (session.isFull) return 'Lista cheia';
  final left = session.spotsLeft;
  return '$left vaga${left == 1 ? '' : 's'}';
}

/// Lado direito da linha do evento: situação em cima, detalhe embaixo
/// ("Inscrições" / "até 14/12", "Em breve" / "abre 01/12").
({String title, String caption}) arenaEventStatusLabels(
  OrganizerEventBadge badge,
  TournamentDetail detail,
) {
  String? local(DateTime? at) =>
      at == null ? null : _dayMonth(toNexagoEventLocal(at));
  final closes = local(detail.registrationClosesAt);
  final opens = local(detail.registrationOpensAt);
  return switch (badge) {
    OrganizerEventBadge.registrationOpen => (
        title: 'Inscrições',
        caption: closes == null ? 'abertas' : 'até $closes',
      ),
    OrganizerEventBadge.lastSpots => (
        title: 'Últimas vagas',
        caption: closes == null ? '' : 'até $closes',
      ),
    OrganizerEventBadge.soldOut => (title: 'Esgotado', caption: ''),
    OrganizerEventBadge.live => (title: 'Ao vivo', caption: ''),
    OrganizerEventBadge.comingSoon => (
        title: 'Em breve',
        caption: opens == null ? '' : 'abre $opens',
      ),
    OrganizerEventBadge.registrationClosed => (
        title: 'Inscrições',
        caption: 'encerradas',
      ),
  };
}
