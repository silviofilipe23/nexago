import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/arenas/domain/arena_booking_waitlist_entry.dart';
import 'package:nexago_app/features/arenas/domain/arena_court.dart';
import 'package:nexago_app/features/arenas/domain/arena_peak_rule.dart';
import 'package:nexago_app/features/arenas/domain/arena_slot.dart';
import 'package:nexago_app/features/arenas/domain/court_slots_logic.dart';

// Sexta 08/11/2030; "agora" bem antes dos horários do dia.
final day = DateTime(2030, 11, 8);
final early = DateTime(2030, 11, 8, 8);

const q1 = ArenaCourt(id: 'q1', name: 'Quadra 1', basePricePerHourReais: 70);
const q2 = ArenaCourt(id: 'q2', name: 'Quadra 2', basePricePerHourReais: 70);
const q3 = ArenaCourt(id: 'q3', name: 'Quadra 3', basePricePerHourReais: 90);

ArenaSlot slot(
  String courtId,
  String start,
  String end, {
  String status = 'available',
  double? price = 70,
}) =>
    ArenaSlot(
      id: '$courtId-$start',
      arenaId: 'a1',
      courtId: courtId,
      date: day,
      startTime: start,
      endTime: end,
      rawStatus: status,
      priceReais: price,
    );

ArenaPeakRule peak({
  String start = '19:00',
  String end = '21:00',
  int minutes = 120,
  List<String> courtIds = const [],
}) =>
    ArenaPeakRule(
      id: 'r1',
      active: true,
      label: 'Pico',
      courtIds: courtIds,
      weekdays: const [],
      startTime: start,
      endTime: end,
      minDurationMinutes: minutes,
    );

List<CourtTime> times(
  List<ArenaSlot> slots, {
  List<ArenaCourt> courts = const [q1, q2],
  int duration = 60,
  DateTime? now,
  List<ArenaPeakRule> rules = const [],
}) =>
    buildCourtTimes(
      daySlots: slots,
      courts: courts,
      durationMinutes: duration,
      day: day,
      now: now ?? early,
      peakRules: rules,
    );

void main() {
  group('buildCourtTimes', () {
    test('conta as quadras livres de cada horário e marca o lotado', () {
      final result = times([
        slot('q1', '18:00', '19:00'),
        slot('q2', '18:00', '19:00'),
        slot('q1', '19:00', '20:00'),
        slot('q2', '19:00', '20:00', status: 'booked'),
        slot('q1', '20:00', '21:00', status: 'booked'),
        slot('q2', '20:00', '21:00', status: 'blocked'),
      ]);

      expect(
          [for (final t in result) t.startTime], ['18:00', '19:00', '20:00']);
      expect([for (final t in result) t.freeCourts], [2, 1, 0]);
      expect([for (final t in result) t.isFull], [false, false, true]);
      expect(result.first.endTime, '19:00');
    });

    test('lista as quadras livres antes das ocupadas, em ordem de nome', () {
      final result = times(
        [
          slot('q1', '18:00', '19:00', status: 'booked'),
          slot('q3', '18:00', '19:00'),
          slot('q2', '18:00', '19:00'),
        ],
        courts: const [q3, q1, q2],
      );

      final rows = result.single.rows;
      expect([for (final r in rows) r.court.id], ['q2', 'q3', 'q1']);
      expect(
        [for (final r in rows) r.state],
        [CourtTimeState.free, CourtTimeState.free, CourtTimeState.occupied],
      );
    });

    test('a duração precisa fechar na mesma quadra, sem buraco', () {
      final result = times(
        [
          slot('q1', '18:00', '19:00'),
          slot('q1', '19:00', '20:00'),
          slot('q2', '18:00', '19:00'),
          slot('q2', '19:00', '20:00', status: 'booked'),
        ],
        duration: 120,
      );

      // 19:00 não fecha 2h em nenhuma quadra: fica de fora.
      expect([for (final t in result) t.startTime], ['18:00']);
      final time = result.single;
      expect(time.endTime, '20:00');
      expect(time.freeCourts, 1);
      final free = time.rows.first;
      expect(free.court.id, 'q1');
      expect(free.slotStartTimes, ['18:00', '19:00']);
      expect(free.priceReais, 140);
    });

    test('quadra em manutenção e horário que já passou ficam de fora', () {
      const closed = ArenaCourt(
        id: 'q2',
        name: 'Quadra 2',
        status: ArenaCourtStatus.maintenance,
      );
      final result = times(
        [
          slot('q1', '18:00', '19:00'),
          slot('q1', '19:00', '20:00'),
          slot('q2', '19:00', '20:00'),
        ],
        courts: const [q1, closed],
        now: DateTime(2030, 11, 8, 18, 30),
      );

      expect([for (final t in result) t.startTime], ['19:00']);
      expect([for (final r in result.single.rows) r.court.id], ['q1']);
    });

    test('quadra livre diz até quando segue livre', () {
      final result = times([
        slot('q1', '18:00', '19:00'),
        slot('q1', '19:00', '20:00'),
        slot('q1', '20:00', '21:00', status: 'booked'),
      ]);

      expect(result.first.rows.single.freeUntil, '20:00');
    });
  });

  group('lista de espera', () {
    test('só entra na fila de horário inteiro reservado', () {
      final result = times(
        [
          slot('q1', '18:00', '19:00', status: 'booked'),
          slot('q1', '19:00', '20:00', status: 'booked'),
          slot('q2', '18:00', '19:00', status: 'booked'),
          slot('q2', '19:00', '20:00'),
          slot('q3', '18:00', '19:00', status: 'blocked'),
          slot('q3', '19:00', '20:00', status: 'booked'),
        ],
        courts: const [q1, q2, q3],
        duration: 120,
      );

      final rows = {for (final r in result.first.rows) r.court.id: r};
      expect(rows['q1']?.canJoinWaitlist, isTrue);
      // Uma hora ainda livre: o servidor recusa a fila.
      expect(rows['q2']?.canJoinWaitlist, isFalse);
      // Bloqueio da arena não é reserva: não tem fila.
      expect(rows['q3']?.canJoinWaitlist, isFalse);
    });
  });

  group('isOnCourtWaitlist', () {
    ArenaBookingWaitlistEntry entry({
      String courtId = 'q1',
      String start = '18:00',
      ArenaBookingWaitlistStatus status = ArenaBookingWaitlistStatus.waiting,
    }) =>
        ArenaBookingWaitlistEntry(
          id: 'w-$courtId-$start',
          arenaId: 'a1',
          courtId: courtId,
          dateKey: '2030-11-08',
          startTime: start,
          endTime: '19:00',
          athleteId: 'u1',
          status: status,
        );

    bool queued(List<ArenaBookingWaitlistEntry> entries) => isOnCourtWaitlist(
          entries,
          arenaId: 'a1',
          courtId: 'q1',
          dateKey: '2030-11-08',
          startTime: '18:00',
          endTime: '19:00',
        );

    test('reconhece a fila ativa do horário exato na quadra', () {
      expect(queued([entry()]), isTrue);
      expect(
        queued([entry(status: ArenaBookingWaitlistStatus.notified)]),
        isTrue,
      );
    });

    test('ignora outra quadra, outro horário e fila encerrada', () {
      expect(queued([entry(courtId: 'q2')]), isFalse);
      expect(queued([entry(start: '17:00')]), isFalse);
      expect(
        queued([entry(status: ArenaBookingWaitlistStatus.expired)]),
        isFalse,
      );
    });
  });

  group('horário de pico', () {
    final slots = [
      slot('q1', '18:00', '19:00'),
      slot('q1', '19:00', '20:00'),
      slot('q1', '20:00', '21:00'),
    ];

    test('duração abaixo do mínimo vira "mínimo de 2h" em vez de livre', () {
      final result = times(slots, courts: const [q1], rules: [peak()]);

      final at18 = result[0];
      final at19 = result[1];
      expect(at18.freeCourts, 1);
      expect(at18.peakMinMinutes, isNull);
      expect(at19.freeCourts, 0);
      expect(at19.isFull, isFalse);
      expect(at19.peakMinMinutes, 120);
      expect(at19.rows.single.state, CourtTimeState.peakMinimum);
    });

    test('duração que cumpre o mínimo fica livre', () {
      final result = times(
        slots,
        courts: const [q1],
        duration: 120,
        rules: [peak()],
      );

      final at19 = result.firstWhere((t) => t.startTime == '19:00');
      expect(at19.rows.single.state, CourtTimeState.free);
    });

    test('sem como cumprir o mínimo, a regra libera o horário', () {
      final result = times(
        [
          slot('q1', '18:00', '19:00', status: 'booked'),
          slot('q1', '19:00', '20:00'),
          slot('q1', '20:00', '21:00', status: 'booked'),
        ],
        courts: const [q1],
        rules: [peak()],
      );

      final at19 = result.firstWhere((t) => t.startTime == '19:00');
      expect(at19.rows.single.state, CourtTimeState.free);
    });

    test('regra de uma quadra só não trava as outras', () {
      final result = times(
        [
          slot('q1', '19:00', '20:00'),
          slot('q1', '20:00', '21:00'),
          slot('q2', '19:00', '20:00'),
          slot('q2', '20:00', '21:00'),
        ],
        rules: [
          peak(courtIds: const ['q1']),
        ],
      );

      final at19 = result.first;
      expect(at19.freeCourts, 1);
      expect(at19.peakMinMinutes, isNull);
      expect(
        [for (final r in at19.rows) (r.court.id, r.state)],
        [
          ('q2', CourtTimeState.free),
          ('q1', CourtTimeState.peakMinimum),
        ],
      );
    });
  });

  group('selectedCourtRow', () {
    final time = times([
      slot('q1', '18:00', '19:00'),
      slot('q2', '18:00', '19:00'),
      slot('q3', '18:00', '19:00', status: 'booked'),
    ], courts: const [
      q1,
      q2,
      q3
    ]).single;

    test('fica na quadra preferida quando ela está livre', () {
      expect(selectedCourtRow(time, 'q2')?.court.id, 'q2');
    });

    test('cai na primeira livre sem preferência ou com a preferida ocupada',
        () {
      expect(selectedCourtRow(time, null)?.court.id, 'q1');
      expect(selectedCourtRow(time, 'q3')?.court.id, 'q1');
    });

    test('sem quadra livre não há escolha', () {
      final full =
          times([slot('q1', '18:00', '19:00', status: 'booked')]).single;
      expect(selectedCourtRow(full, 'q1'), isNull);
    });
  });

  group('durações', () {
    test('múltiplos do passo de cada quadra, até 3h', () {
      expect(courtDurationOptions(const [q1, q2]), [60, 120, 180]);
      expect(
        courtDurationOptions(const [
          q1,
          ArenaCourt(id: 'q9', name: 'Quadra 9', slotDurationMinutes: 90),
        ]),
        [60, 90, 120, 180],
      );
    });

    test('começa em 1h quando existe; senão, na menor', () {
      expect(defaultCourtDuration(const [30, 60, 90]), 60);
      expect(defaultCourtDuration(const [90, 180]), 90);
    });

    test('preço da duração é o da quadra mais barata', () {
      final same = courtDurationPrice(
        courts: const [q1, q2],
        arenaFallbackPerHourReais: null,
        minutes: 120,
      );
      expect(same?.priceReais, 140);
      expect(same?.varies, isFalse);

      final mixed = courtDurationPrice(
        courts: const [q1, q3],
        arenaFallbackPerHourReais: null,
        minutes: 60,
      );
      expect(mixed?.priceReais, 70);
      expect(mixed?.varies, isTrue);
    });

    test('sem preço em nenhuma quadra não mostra valor', () {
      const noPrice = ArenaCourt(id: 'q8', name: 'Quadra 8');
      expect(
        courtDurationPrice(
          courts: const [noPrice],
          arenaFallbackPerHourReais: null,
          minutes: 60,
        ),
        isNull,
      );
    });
  });

  group('rótulos', () {
    test('horário mostra quantas quadras, lotado ou o mínimo do pico', () {
      final result = times(
        [
          slot('q1', '17:00', '18:00'),
          slot('q2', '17:00', '18:00'),
          slot('q1', '18:00', '19:00'),
          slot('q2', '18:00', '19:00', status: 'booked'),
          slot('q1', '19:00', '20:00', status: 'booked'),
          slot('q2', '19:00', '20:00', status: 'booked'),
          slot('q1', '20:00', '21:00'),
          slot('q1', '21:00', '22:00'),
        ],
        rules: [peak(start: '20:00', end: '22:00')],
      );

      expect(
        [for (final t in result) courtTimeChipSubtitle(t)],
        ['2 quadras', '1 quadra', 'Lotado', 'mín. 2h', 'mín. 2h'],
      );
    });

    test('linha da quadra: livre até, pico ou ocupada', () {
      final result = times(
        [
          slot('q1', '19:00', '20:00'),
          slot('q1', '20:00', '21:00'),
          slot('q2', '19:00', '20:00'),
          slot('q2', '20:00', '21:00'),
          slot('q3', '19:00', '20:00', status: 'booked'),
        ],
        courts: const [q1, q2, q3],
        rules: [
          peak(courtIds: const ['q2']),
        ],
      );

      final rows = {for (final r in result.first.rows) r.court.id: r};
      expect(
        courtRowSubtitle(rows['q1']!, surface: 'Areia'),
        'Areia · livre até 21:00',
      );
      expect(courtRowSubtitle(rows['q1']!), 'livre até 21:00');
      expect(
        courtRowSubtitle(rows['q2']!, surface: 'Areia'),
        'Horário concorrido · mínimo de 2h',
      );
      expect(
        courtRowSubtitle(rows['q3']!, surface: 'Areia'),
        'Ocupada neste horário',
      );
    });
  });
}
