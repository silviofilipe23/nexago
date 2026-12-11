import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/arenas/domain/arena_club_session.dart';

ArenaClubSession _session(
  String id, {
  required String date,
  required String startTime,
  DateTime? startAt,
  String status = 'scheduled',
}) {
  return ArenaClubSession(
    id: id,
    clubId: 'club-1',
    arenaId: 'arena-1',
    arenaName: 'Arena Teste',
    clubName: 'Clubinho da Sexta',
    date: date,
    startTime: startTime,
    endTime: '22:00',
    startAt: startAt,
    courtIds: const ['c1'],
    courtNames: const ['Quadra 1'],
    capacity: 16,
    priceReais: 15,
    cancelWindowHours: 2,
    allowOnsitePayment: false,
    confirmedCount: 0,
    pendingCount: 0,
    status: status,
    source: 'recurring',
  );
}

void main() {
  final now = DateTime(2026, 12, 11, 18);

  test('tira cancelada e a que já começou, e ordena pelo relógio', () {
    final result = openClubSessionsForDiscovery(
      [
        _session('sab',
            date: '2026-12-12',
            startTime: '09:00',
            startAt: DateTime(2026, 12, 12, 9)),
        _session('hoje-cedo',
            date: '2026-12-11',
            startTime: '15:00',
            startAt: DateTime(2026, 12, 11, 15)),
        _session('hoje-noite',
            date: '2026-12-11',
            startTime: '19:00',
            startAt: DateTime(2026, 12, 11, 19)),
        _session('cancelada',
            date: '2026-12-11',
            startTime: '20:00',
            startAt: DateTime(2026, 12, 11, 20),
            status: 'canceled'),
      ],
      now: now,
    );

    expect(result.map((s) => s.id), ['hoje-noite', 'sab']);
  });

  test('sessão sem startAt fica (não dá para saber se já começou)', () {
    final result = openClubSessionsForDiscovery(
      [_session('sem-hora', date: '2026-12-11', startTime: '19:00')],
      now: now,
    );

    expect(result.map((s) => s.id), ['sem-hora']);
  });
}
