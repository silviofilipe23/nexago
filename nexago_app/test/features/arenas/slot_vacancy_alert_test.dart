import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/arenas/domain/slot_vacancy_alert.dart';

/// Aviso de vaga: o do dia inteiro (como sempre foi) e o por horário.
void main() {
  final day = DateTime(2030, 11, 8);

  group('documentId', () {
    test('day alert keeps the old arena_court_date id', () {
      expect(
        SlotVacancyAlertKey(arenaId: 'a1', courtId: 'q1', date: day).documentId,
        'a1_q1_2030-11-08',
      );
    });

    test('time alert appends HHMM', () {
      expect(
        SlotVacancyAlertKey(
          arenaId: 'a1',
          courtId: 'q1',
          date: day,
          startTime: '19:00',
          endTime: '20:00',
        ).documentId,
        'a1_q1_2030-11-08_1900',
      );
    });
  });

  test('keys differ by time but not by end time', () {
    final base = SlotVacancyAlertKey(arenaId: 'a1', courtId: 'q1', date: day);
    final at19 = SlotVacancyAlertKey(
      arenaId: 'a1',
      courtId: 'q1',
      date: day,
      startTime: '19:00',
      endTime: '20:00',
    );
    final at19Longer = SlotVacancyAlertKey(
      arenaId: 'a1',
      courtId: 'q1',
      date: day,
      startTime: '19:00',
      endTime: '21:00',
    );
    expect(base == at19, isFalse);
    expect(at19 == at19Longer, isTrue);
    expect(at19.hashCode, at19Longer.hashCode);
  });

  group('Firestore', () {
    test('day alert writes no time fields', () {
      final map = const SlotVacancyAlert(
        id: 'x',
        arenaId: 'a1',
        courtId: 'q1',
        dateKey: '2030-11-08',
      ).toFirestore();
      expect(map.containsKey('startTime'), isFalse);
      expect(map.containsKey('endTime'), isFalse);
      expect(map['date'], '2030-11-08');
    });

    test('time alert round-trips startTime and endTime', () {
      final map = const SlotVacancyAlert(
        id: 'x',
        arenaId: 'a1',
        courtId: 'q1',
        dateKey: '2030-11-08',
        startTime: '19:00',
        endTime: '20:00',
      ).toFirestore();
      expect(map['startTime'], '19:00');
      expect(map['endTime'], '20:00');

      final back = SlotVacancyAlert.fromFirestore('x', map);
      expect(back.startTime, '19:00');
      expect(back.endTime, '20:00');
      expect(back.isTimeAlert, isTrue);
    });

    test('old doc without time reads as a day alert', () {
      final alert = SlotVacancyAlert.fromFirestore('x', {
        'arenaId': 'a1',
        'courtId': 'q1',
        'date': '2030-11-08',
        'startTime': '  ',
      });
      expect(alert.startTime, isNull);
      expect(alert.isTimeAlert, isFalse);
      expect(alert.active, isTrue);
    });
  });

  group('activeAlertStartTimes', () {
    SlotVacancyAlert alert(
      String courtId, {
      String? startTime,
      bool active = true,
    }) =>
        SlotVacancyAlert(
          id: '$courtId-$startTime',
          arenaId: 'a1',
          courtId: courtId,
          dateKey: '2030-11-08',
          startTime: startTime,
          active: active,
        );

    test('only active time alerts on the given courts count', () {
      final starts = activeAlertStartTimes(
        [
          alert('q1', startTime: '19:00'),
          alert('q2', startTime: '20:00', active: false),
          alert('q3', startTime: '21:00'),
          alert('q1'),
        ],
        {'q1', 'q2'},
      );
      expect(starts, {'19:00'});
    });

    test('nothing when there are no alerts', () {
      expect(activeAlertStartTimes(const [], {'q1'}), isEmpty);
    });
  });

  test('timeAlertKeys builds one key per court for the same time', () {
    final keys = timeAlertKeys(
      arenaId: 'a1',
      courtIds: ['q1', 'q2'],
      day: day,
      startTime: '19:00',
      endTime: '20:00',
    );
    expect(keys.map((k) => k.documentId), [
      'a1_q1_2030-11-08_1900',
      'a1_q2_2030-11-08_1900',
    ]);
    expect(keys.every((k) => k.endTime == '20:00'), isTrue);
  });
}
