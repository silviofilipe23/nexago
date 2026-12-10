import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/arenas/domain/arena_court.dart';
import 'package:nexago_app/features/arenas/domain/arena_slot.dart';
import 'package:nexago_app/features/arenas/domain/court_slots_day_logic.dart';
import 'package:nexago_app/features/arenas/domain/slot_vacancy_alert.dart';

/// Dia lotado na arena inteira (canvas Q2): quando a tela traz as sugestões
/// e o aviso do dia, e o aviso valendo para todas as quadras.
final day = DateTime(2030, 11, 8);
final morning = DateTime(2030, 11, 8, 8);

const courts = [
  ArenaCourt(id: 'q1', name: 'Quadra 1'),
  ArenaCourt(id: 'q2', name: 'Quadra 2'),
];

ArenaSlot slot(
  String courtId,
  String start,
  String status, {
  DateTime? date,
}) {
  final h = int.parse(start.substring(0, 2));
  return ArenaSlot(
    id: '$courtId-$start',
    arenaId: 'a1',
    courtId: courtId,
    date: date ?? day,
    startTime: start,
    endTime: '${(h + 1).toString().padLeft(2, '0')}:00',
    rawStatus: status,
  );
}

SlotVacancyAlert alert(
  String courtId, {
  String dateKey = '2030-11-08',
  String? startTime,
  bool active = true,
}) =>
    SlotVacancyAlert(
      id: '$courtId-$dateKey',
      arenaId: 'a1',
      courtId: courtId,
      dateKey: dateKey,
      startTime: startTime,
      active: active,
    );

void main() {
  group('courtDayAvailability', () {
    CourtDayAvailability availability(
      List<ArenaSlot> slots, {
      List<ArenaCourt> list = courts,
      DateTime? now,
    }) =>
        courtDayAvailability(
          daySlots: slots,
          courts: list,
          day: day,
          now: now ?? morning,
        );

    test('um horário livre em qualquer quadra deixa o dia aberto', () {
      expect(
        availability([
          slot('q1', '18:00', 'booked'),
          slot('q2', '18:00', 'available'),
        ]),
        CourtDayAvailability.open,
      );
    });

    test('tudo reservado ou bloqueado lota o dia', () {
      expect(
        availability([
          slot('q1', '18:00', 'booked'),
          slot('q2', '18:00', 'blocked'),
        ]),
        CourtDayAvailability.fullyBooked,
      );
    });

    test('sem grade nas quadras é dia sem horários', () {
      expect(availability(const []), CourtDayAvailability.noSchedule);
    });

    test('horário livre de quadra fora da reserva não conta', () {
      expect(
        availability(
          [
            slot('q1', '18:00', 'booked'),
            slot('q9', '18:00', 'available'),
          ],
          list: const [ArenaCourt(id: 'q1', name: 'Quadra 1')],
        ),
        CourtDayAvailability.fullyBooked,
      );
      expect(
        availability(
          [slot('q9', '18:00', 'available')],
          list: const [ArenaCourt(id: 'q1', name: 'Quadra 1')],
        ),
        CourtDayAvailability.noSchedule,
      );
    });

    test('dia que já passou inteiro não vira lotado', () {
      expect(
        availability(
          [slot('q1', '08:00', 'booked')],
          now: DateTime(2030, 11, 8, 23),
        ),
        CourtDayAvailability.open,
      );
    });
  });

  group('firstFreeCourtSlotAfter', () {
    final saturday = DateTime(2030, 11, 9);
    final sunday = DateTime(2030, 11, 10);

    test('pega o dia mais próximo, o horário mais cedo e a quadra pelo nome',
        () {
      final picked = firstFreeCourtSlotAfter(
        slots: [
          slot('q1', '08:00', 'available', date: sunday),
          slot('q2', '19:00', 'available', date: saturday),
          slot('q2', '18:00', 'available', date: saturday),
          slot('q1', '18:00', 'available', date: saturday),
          slot('q1', '17:00', 'booked', date: saturday),
        ],
        courts: courts,
        after: day,
        now: morning,
      );
      expect(picked?.courtId, 'q1');
      expect(picked?.startTime, '18:00');
      expect(picked?.date, saturday);
    });

    test('ignora o próprio dia, quadra fora da reserva e horário passado', () {
      expect(
        firstFreeCourtSlotAfter(
          slots: [
            slot('q1', '18:00', 'available'),
            slot('q9', '18:00', 'available', date: saturday),
          ],
          courts: courts,
          after: day,
          now: morning,
        ),
        isNull,
      );
      expect(
        firstFreeCourtSlotAfter(
          slots: [slot('q1', '08:00', 'available', date: saturday)],
          courts: courts,
          after: day,
          now: DateTime(2030, 11, 9, 12),
        ),
        isNull,
      );
    });
  });

  group('textos do bloco', () {
    test('título: dia lotado ou sem horários', () {
      expect(
        courtDayBannerTitle(
          CourtDayAvailability.fullyBooked,
          lotouLabel: 'Sexta-feira lotou.',
        ),
        'Sexta-feira lotou.',
      );
      expect(
        courtDayBannerTitle(
          CourtDayAvailability.noSchedule,
          lotouLabel: 'Sexta-feira lotou.',
        ),
        'Sem horários neste dia',
      );
    });

    test('texto aponta a fila e conta as alternativas', () {
      expect(
        courtDayBannerSubtitle(
          CourtDayAvailability.fullyBooked,
          alternativeCount: 0,
        ),
        'Todas as quadras estão reservadas. Toque em um horário para entrar '
        'na lista de espera de uma quadra.',
      );
      expect(
        courtDayBannerSubtitle(
          CourtDayAvailability.fullyBooked,
          alternativeCount: 1,
        ),
        endsWith('Ou veja 1 alternativa abaixo.'),
      );
      expect(
        courtDayBannerSubtitle(
          CourtDayAvailability.noSchedule,
          alternativeCount: 3,
        ),
        'A arena não abriu horários para este dia. '
        'Ou veja 3 alternativas abaixo.',
      );
    });
  });

  group('aviso do dia em todas as quadras', () {
    test('ligado só quando toda quadra tem o aviso do dia inteiro', () {
      expect(
        hasCourtDayAlerts(
          [alert('q1'), alert('q2')],
          courts: courts,
          dateKey: '2030-11-08',
        ),
        isTrue,
      );
      expect(
        hasCourtDayAlerts(
          [alert('q1')],
          courts: courts,
          dateKey: '2030-11-08',
        ),
        isFalse,
      );
      expect(
        hasCourtDayAlerts(const [], courts: const [], dateKey: '2030-11-08'),
        isFalse,
      );
    });

    test('aviso de horário, inativo ou de outro dia não cobre a quadra', () {
      final missing = courtsWithoutDayAlert(
        [
          alert('q1', startTime: '18:00'),
          alert('q1', active: false),
          alert('q2', dateKey: '2030-11-09'),
        ],
        courts: courts,
        dateKey: '2030-11-08',
      );
      expect([for (final c in missing) c.id], ['q1', 'q2']);
    });
  });
}
