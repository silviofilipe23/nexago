import 'package:cloud_functions/cloud_functions.dart';

import '../domain/match_ops/schedule_logic.dart';
import '../../../core/firebase/functions_region.dart';

class OrganizerMatchScheduleService {
  OrganizerMatchScheduleService({FirebaseFunctions? functions})
      : _functions = functions ?? nexagoFunctions;

  final FirebaseFunctions _functions;

  Future<Map<String, dynamic>> scheduleMatch({
    required String matchId,
    required String courtId,
    required DateTime scheduleTime,
    required DateTime scheduleEndTime,
    required String dayKey,
  }) async {
    final callable = _functions.httpsCallable('scheduleMatch');
    final result = await callable.call({
      'matchId': matchId.trim(),
      'courtId': courtId.trim(),
      'scheduleTime': scheduleTime.toIso8601String(),
      'scheduleEndTime': scheduleEndTime.toIso8601String(),
      'dayKey': dayKey.trim().isNotEmpty
          ? dayKey.trim()
          : ScheduleLogic.dayKeyFromDate(scheduleTime),
    });
    return Map<String, dynamic>.from(result.data as Map? ?? {});
  }

  Future<Map<String, dynamic>> rescheduleMatch({
    required String matchId,
    required String courtId,
    required DateTime scheduleTime,
    required DateTime scheduleEndTime,
    String dayKey = '',
  }) async {
    final callable = _functions.httpsCallable('rescheduleMatch');
    final result = await callable.call({
      'matchId': matchId.trim(),
      'courtId': courtId.trim(),
      'scheduleTime': scheduleTime.toIso8601String(),
      'scheduleEndTime': scheduleEndTime.toIso8601String(),
      if (dayKey.isNotEmpty) 'dayKey': dayKey,
    });
    return Map<String, dynamic>.from(result.data as Map? ?? {});
  }

  /// Define só a quadra de uma partida sem horário (`courtId` nulo ou vazio
  /// tira a quadra). Não mexe em horário nem na fila da quadra — mesma
  /// callable da "Partida selecionada" do portal.
  Future<void> assignMatchCourt({
    required String matchId,
    String? courtId,
  }) async {
    final callable = _functions.httpsCallable('assignMatchCourt');
    await callable.call({
      'matchId': matchId.trim(),
      'courtId': courtId?.trim() ?? '',
    });
  }

  Future<void> unscheduleMatch({required String matchId}) async {
    final callable = _functions.httpsCallable('unscheduleMatch');
    await callable.call({'matchId': matchId.trim()});
  }

  Future<Map<String, dynamic>> autoScheduleTournamentDay({
    required String tournamentId,
    required String dayKey,
    bool preview = true,
    bool avoidAthleteConflict = true,
    bool respectBracketDeps = true,
    String? dayStart,
  }) async {
    final callable = _functions.httpsCallable('autoScheduleTournamentDay');
    final result = await callable.call({
      'tournamentId': tournamentId.trim(),
      'dayKey': dayKey.trim(),
      'preview': preview,
      'avoidAthleteConflict': avoidAthleteConflict,
      'respectBracketDeps': respectBracketDeps,
      if (dayStart != null && dayStart.trim().isNotEmpty)
        'dayStart': dayStart.trim(),
    });
    return _normalizeCallableMap(result.data);
  }

  Future<bool> updateMatchOpsSettings({
    required String tournamentId,
    required bool dynamicRescheduleEnabled,
  }) async {
    final callable = _functions.httpsCallable('updateMatchOpsSettings');
    final result = await callable.call({
      'tournamentId': tournamentId.trim(),
      'dynamicRescheduleEnabled': dynamicRescheduleEnabled,
    });
    final data = Map<String, dynamic>.from(result.data as Map? ?? {});
    return data['dynamicRescheduleEnabled'] == true;
  }

  static Map<String, dynamic> _normalizeCallableMap(dynamic raw) {
    if (raw is! Map) return {};
    final map = Map<String, dynamic>.from(raw);
    final slots = map['slots'];
    if (slots is List) {
      map['slots'] = slots
          .whereType<Map>()
          .map((slot) => Map<String, dynamic>.from(slot))
          .toList();
    }
    final skipped = map['skipped'];
    if (skipped is List) {
      map['skipped'] = skipped
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    }
    return map;
  }

  Future<void> callMatchToCourt({
    required String matchId,
    required String courtId,
  }) async {
    final callable = _functions.httpsCallable('callMatchToCourt');
    await callable.call({
      'matchId': matchId.trim(),
      'courtId': courtId.trim(),
    });
  }

  Future<void> releaseMatchAfterCheckIn({required String matchId}) async {
    final callable = _functions.httpsCallable('releaseMatchAfterCheckIn');
    await callable.call({'matchId': matchId.trim()});
  }

  Future<void> declareMatchWalkover({
    required String matchId,
    required String winnerTeamId,
    String loserStatus = 'wo',
  }) async {
    final callable = _functions.httpsCallable('declareMatchWalkover');
    await callable.call({
      'matchId': matchId.trim(),
      'winnerTeamId': winnerTeamId.trim(),
      'loserStatus': loserStatus,
    });
  }

  /// Grava o placar com validação autoritativa no servidor.
  /// Retorna `{ok, completed, winnerId}`.
  Future<Map<String, dynamic>> submitMatchResult({
    required String matchId,
    required List<Map<String, Object>> sets,
    int? bestOf,
  }) async {
    final callable = _functions.httpsCallable('submitMatchResult');
    final result = await callable.call({
      'matchId': matchId.trim(),
      'sets': sets,
      if (bestOf != null) 'bestOf': bestOf,
    });
    return Map<String, dynamic>.from(result.data as Map? ?? {});
  }

  /// Atualiza o placar "ao vivo" (games/sets do set em andamento) de uma
  /// partida `In Progress`; a primeira chamada também marca a partida como
  /// `In Progress`. Retorna `{ok}`.
  Future<Map<String, dynamic>> updateLiveMatchScore({
    required String matchId,
    required int setsA,
    required int setsB,
    required int currentGamesA,
    required int currentGamesB,
  }) async {
    final callable = _functions.httpsCallable('updateLiveMatchScore');
    final result = await callable.call({
      'matchId': matchId.trim(),
      'setsA': setsA,
      'setsB': setsB,
      'currentGamesA': currentGamesA,
      'currentGamesB': currentGamesB,
    });
    return Map<String, dynamic>.from(result.data as Map? ?? {});
  }

  Future<void> validateMatchResult({required String matchId}) async {
    final callable = _functions.httpsCallable('validateMatchResult');
    await callable.call({'matchId': matchId.trim()});
  }

  Future<void> advanceBracketWinner({required String matchId}) async {
    final callable = _functions.httpsCallable('advanceBracketWinner');
    await callable.call({'matchId': matchId.trim()});
  }

  Future<void> applyLeagueRankingForMatch({required String matchId}) async {
    final callable = _functions.httpsCallable('applyLeagueRankingForMatch');
    await callable.call({'matchId': matchId.trim()});
  }
}
