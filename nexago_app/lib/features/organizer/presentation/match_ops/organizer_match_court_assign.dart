import 'package:nexago_app/core/time/nexago_event_timezone.dart';

import '../../data/organizer_match_schedule_service.dart';
import '../../domain/match_ops/match_ops_models.dart';
import '../../domain/match_ops/schedule_logic.dart';
import '../../../tournaments/domain/tournament_match.dart';

/// Grava a quadra da partida pela agenda: remarca quando já tem horário,
/// agenda para agora quando não tem. Usado no check-in e nos atalhos de
/// quadra da Central no tablet.
Future<void> assignOrganizerMatchCourt({
  required OrganizerMatchScheduleService service,
  required TournamentMatch match,
  required String courtId,
  required TournamentMatchOpsConfig config,
}) async {
  final trimmed = courtId.trim();
  if (trimmed.isEmpty) return;

  final durationMin = match.scheduleSlotMin(config.defaultMatchDurationMin);
  final dayKey = config.activeDayKey.isNotEmpty
      ? config.activeDayKey
      : ScheduleLogic.dayKeyFromDate(nexagoEventNow());
  final start = match.scheduleTime ?? nexagoEventNow();
  final end =
      match.scheduleEndTime ?? start.add(Duration(minutes: durationMin));

  if (match.scheduleTime != null) {
    await service.rescheduleMatch(
      matchId: match.id,
      courtId: trimmed,
      scheduleTime: start,
      scheduleEndTime: end,
      dayKey: match.dayKey.isNotEmpty ? match.dayKey : dayKey,
    );
    return;
  }
  await service.scheduleMatch(
    matchId: match.id,
    courtId: trimmed,
    scheduleTime: start,
    scheduleEndTime: end,
    dayKey: dayKey,
  );
}

/// Rótulo curto da quadra para os atalhos: "Quadra 2" → "Q2". Nome sem
/// número fica como está.
String organizerCourtShortLabel(TournamentCourt court) {
  final name = court.name.trim().isNotEmpty ? court.name.trim() : court.id;
  final numbered = RegExp(
    r'^(?:quadra|q)\s*(\d+)$',
    caseSensitive: false,
  ).firstMatch(name);
  if (numbered != null) return 'Q${numbered.group(1)}';
  if (RegExp(r'^\d+$').hasMatch(name)) return 'Q$name';
  return name;
}
