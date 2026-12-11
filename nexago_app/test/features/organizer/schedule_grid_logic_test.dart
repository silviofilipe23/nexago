import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/time/nexago_event_timezone.dart';
import 'package:nexago_app/features/organizer/domain/match_ops/schedule_grid_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_set.dart';

TournamentMatch _match({
  String status = 'scheduled',
  DateTime? scheduleTime,
  DateTime? scheduleEndTime,
  String courtId = 'Q1',
  String? teamADescription,
  String? teamBDescription,
  List<TournamentMatchSet> sets = const [],
  int matchNumber = 1,
  String matchType = 'wb',
  String poolId = '',
  bool isGroupMatch = false,
}) {
  return TournamentMatch(
    id: 'm1',
    tournamentId: 't1',
    categoryId: 'cat1',
    round: 3,
    matchType: matchType,
    poolId: poolId,
    teamAId: 'a',
    teamBId: 'b',
    status: status,
    resultA: '',
    resultB: '',
    isGroupMatch: isGroupMatch,
    matchNumber: matchNumber,
    courtId: courtId,
    scheduleTime: scheduleTime,
    scheduleEndTime: scheduleEndTime,
    teamADescription: teamADescription ?? 'Igor / João',
    teamBDescription: teamBDescription ?? 'Bruno / Carlos',
    sets: sets,
  );
}

void main() {
  setUpAll(() async {
    await initializeNexagoEventTimezone();
  });

  group('ScheduleGridLogic', () {
    test('buildTimeSlots creates 30-minute increments in São Paulo', () {
      final day = nexagoEventDayKeyAnchor('2026-06-16')!;
      final slots = ScheduleGridLogic.buildTimeSlots(
        day: day,
        dayStart: '08:00',
        dayEnd: '10:00',
      );
      expect(slots.length, 4);
      expect(ScheduleGridLogic.timeLabel(slots.first), '08:00');
      expect(ScheduleGridLogic.timeLabel(slots[1]), '08:30');
    });

    test('matchStartMinute uses the real start, not the slot', () {
      final gridStart = nexagoEventDateTime(
        year: 2026,
        month: 6,
        day: 16,
        hour: 8,
      );
      final match = _match(
        scheduleTime: nexagoEventDateTime(
          year: 2026,
          month: 6,
          day: 16,
          hour: 9,
          minute: 35,
        ),
      );
      expect(
        ScheduleGridLogic.matchStartMinute(match: match, gridStart: gridStart),
        95,
      );
    });

    test('matchStartMinute aligns SP wall clock when scheduleTime is local',
        () {
      final gridStart = nexagoEventDateTime(
        year: 2026,
        month: 6,
        day: 16,
        hour: 8,
      );
      // Simula Timestamp.toDate() no fuso de São Paulo (14:30 local).
      final scheduleLocal = nexagoEventDateTime(
        year: 2026,
        month: 6,
        day: 16,
        hour: 14,
        minute: 30,
      ).toLocal();
      final match = _match(scheduleTime: scheduleLocal);
      expect(
        ScheduleGridLogic.matchStartMinute(match: match, gridStart: gridStart),
        390,
      );
      expect(ScheduleGridLogic.timeLabel(scheduleLocal), '14:30');
    });

    test('matchDurationMinutes prefers the stored end time', () {
      final match = _match(
        scheduleTime: nexagoEventDateTime(
          year: 2026,
          month: 6,
          day: 16,
          hour: 8,
        ),
        scheduleEndTime: nexagoEventDateTime(
          year: 2026,
          month: 6,
          day: 16,
          hour: 8,
          minute: 50,
        ),
      );
      expect(
        ScheduleGridLogic.matchDurationMinutes(match, defaultDurationMin: 30),
        50,
      );
    });

    test('matchDurationMinutes falls back to the tournament default', () {
      final match = _match(
        scheduleTime: nexagoEventDateTime(
          year: 2026,
          month: 6,
          day: 16,
          hour: 8,
        ),
      );
      expect(
        ScheduleGridLogic.matchDurationMinutes(match, defaultDurationMin: 40),
        40,
      );
    });

    test('matchTimeRange shows the real start and end, like the portal', () {
      final match = _match(
        scheduleTime: nexagoEventDateTime(
          year: 2026,
          month: 6,
          day: 16,
          hour: 9,
          minute: 35,
        ),
      );
      expect(
        ScheduleGridLogic.matchTimeRange(match, defaultDurationMin: 50),
        '09:35–10:25',
      );
    });

    test('dayNumericLabel formats the day as dd/MM', () {
      expect(ScheduleGridLogic.dayNumericLabel('2026-06-07'), '07/06');
      expect(ScheduleGridLogic.dayNumericLabel('invalid'), 'invalid');
    });

    test('matchScoreLabel joins the sets and is empty without points', () {
      expect(ScheduleGridLogic.matchScoreLabel(_match()), '');
      expect(
        ScheduleGridLogic.matchScoreLabel(
          _match(
            sets: const [
              TournamentMatchSet(a: 21, b: 15),
              TournamentMatchSet(a: 18, b: 21),
            ],
          ),
        ),
        '21-15, 18-21',
      );
    });

    test('teamLine shortens second player name', () {
      expect(
        ScheduleGridLogic.teamLine(description: 'Igor / João'),
        'Igor / J.',
      );
    });

    test('teamLine keeps bracket placeholders readable', () {
      expect(
        ScheduleGridLogic.teamLine(description: 'Vencedor Jogo #25'),
        'Venc. Jogo #25',
      );
      expect(
        ScheduleGridLogic.teamLine(description: 'Perdedor Jogo #29'),
        'Perd. Jogo #29',
      );
      expect(
        ScheduleGridLogic.teamLine(description: '1º Grupo A'),
        '1º Grupo A',
      );
      expect(
        ScheduleGridLogic.teamLine(description: '2º Grupo B'),
        '2º Grupo B',
      );
    });

    test('matchPhase detects live and finished', () {
      expect(
        ScheduleGridLogic.matchPhase(_match(status: 'in_progress')),
        ScheduleGridMatchPhase.live,
      );
      expect(
        ScheduleGridLogic.matchPhase(_match(status: 'completed')),
        ScheduleGridMatchPhase.finished,
      );
    });

    test('unscheduledCount ignores scheduled matches', () {
      final matches = [
        _match(
          scheduleTime: nexagoEventDateTime(
            year: 2026,
            month: 6,
            day: 16,
            hour: 8,
          ),
          courtId: 'Q1',
        ),
        _match(courtId: ''),
      ];
      expect(ScheduleGridLogic.unscheduledCount(matches), 1);
    });

    test('gridTimeSlotsForDay covers 07:00 through 23:30 SP', () {
      const dayKey = '2026-06-16';
      final slots = ScheduleGridLogic.gridTimeSlotsForDay(dayKey: dayKey);
      expect(slots.isNotEmpty, isTrue);
      expect(ScheduleGridLogic.timeLabel(slots.first), '07:00');
      expect(ScheduleGridLogic.timeLabel(slots.last), '23:30');
      expect(slots.length, 34);
    });

    test('matchCardHeader includes match number and phase label', () {
      final match = _match(
        matchNumber: 7,
        matchType: 'Group',
        poolId: 'A',
        isGroupMatch: true,
      );
      final header = ScheduleGridLogic.matchCardHeader(
        match: match,
        categoryCompactLabel: 'MASC · INICIANTE',
        categoryMatches: [match],
      );
      expect(header.eyebrow, '#7 · MASC · INICIANTE');
      expect(header.phaseLabel, contains('GRUPO'));
    });

    test('categoryTones follows the tournament category order', () {
      final tones = ScheduleGridLogic.categoryTones(['cat-b', 'cat-a', '']);
      expect(tones.keys, ['cat-b', 'cat-a']);
      expect(tones['cat-b'], ScheduleGridLogic.categoryTonePalette[0]);
      expect(tones['cat-a'], ScheduleGridLogic.categoryTonePalette[1]);
    });

    test('categoryTones wraps around the portal palette', () {
      final ids = [for (var i = 0; i < 9; i++) 'c$i'];
      final tones = ScheduleGridLogic.categoryTones(ids);
      expect(tones['c8'], ScheduleGridLogic.categoryTonePalette[0]);
    });

    test('gridTimeSlotsForDay expands when match ends after 23:30', () {
      const dayKey = '2026-06-16';
      final lateMatch = _match(
        scheduleTime: nexagoEventDateTime(
          year: 2026,
          month: 6,
          day: 16,
          hour: 23,
          minute: 15,
        ),
        scheduleEndTime: nexagoEventDateTime(
          year: 2026,
          month: 6,
          day: 17,
          hour: 0,
          minute: 15,
        ),
      );
      final slots = ScheduleGridLogic.gridTimeSlotsForDay(
        dayKey: dayKey,
        dayMatches: [lateMatch],
        defaultDurationMin: 50,
      );
      expect(slots.length, greaterThan(34));
    });
  });
}
