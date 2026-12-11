import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/arenas/domain/arena_club_session.dart';
import 'package:nexago_app/features/arenas/domain/club_discovery_filters.dart';
import 'package:nexago_app/features/arenas/domain/club_sessions_discovery_logic.dart';

ArenaClubSession _session(
  String id, {
  String date = '2026-12-12',
  String startTime = '09:00',
  String endTime = '13:00',
  String arenaId = 'vegeton',
  String arenaName = 'Vegeton Beach Club',
  List<String> courtIds = const ['c1', 'c2', 'c3', 'c4'],
  int capacity = 24,
  int confirmed = 0,
  int pending = 0,
}) {
  return ArenaClubSession(
    id: id,
    clubId: 'club-$id',
    arenaId: arenaId,
    arenaName: arenaName,
    clubName: 'Clubinho nexaGO',
    date: date,
    startTime: startTime,
    endTime: endTime,
    courtIds: courtIds,
    courtNames: const [],
    capacity: capacity,
    priceReais: 5,
    cancelWindowHours: 2,
    allowOnsitePayment: true,
    confirmedCount: confirmed,
    pendingCount: pending,
    status: 'scheduled',
    source: 'series',
  );
}

ClubParticipant _participant(
  String id, {
  String sessionId = 's1',
  String status = 'confirmed',
  String? photo,
}) {
  return ClubParticipant(
    sessionId: sessionId,
    athleteId: id,
    athleteName: 'Atleta $id',
    athletePhotoUrl: photo,
    clubId: 'club',
    arenaId: 'arena',
    arenaName: 'Arena',
    clubName: 'Clubinho',
    date: '2026-12-12',
    startTime: '09:00',
    endTime: '13:00',
    status: status,
    paymentMethod: 'pix',
    amountReais: 5,
    refundStatus: 'none',
  );
}

void main() {
  // Sexta-feira, 11/12/2026.
  final now = DateTime(2026, 12, 11, 18);

  group('filtro por dia', () {
    test('"Todos" e um chip por dia com clubinho, em ordem e sem repetir', () {
      final days = buildClubDayOptions(
        [
          _session('dom', date: '2026-12-13'),
          _session('hoje', date: '2026-12-11'),
          _session('sab1', date: '2026-12-12'),
          _session('sab2', date: '2026-12-12'),
        ],
        now: now,
      );

      expect(days.map((d) => d.dayKey), [
        null,
        '2026-12-11',
        '2026-12-12',
        '2026-12-13',
      ]);
      expect(days.map((d) => d.label),
          ['Todos', 'Hoje', 'Sáb 12/12', 'Dom 13/12']);
      expect(days.map((d) => d.wideLabel), [
        'Todos',
        'Hoje · Sex',
        'Sáb 12/12',
        'Dom 13/12',
      ]);
    });

    test('sem clubinho, só "Todos"', () {
      expect(buildClubDayOptions(const [], now: now).single.label, 'Todos');
    });

    test('filtra por dia e por arena; nulo é "todos"', () {
      final sessions = [
        _session('a', date: '2026-12-12'),
        _session('b', date: '2026-12-13'),
        _session('c', date: '2026-12-12', arenaId: 'goyaz'),
      ];

      expect(filterClubSessions(sessions).map((s) => s.id), ['a', 'b', 'c']);
      expect(
        filterClubSessions(sessions, dayKey: '2026-12-12').map((s) => s.id),
        ['a', 'c'],
      );
      expect(
        filterClubSessions(
          sessions,
          dayKey: '2026-12-12',
          filters: const ClubDiscoveryFilters(arenaId: 'goyaz'),
        ).map((s) => s.id),
        ['c'],
      );
    });

    test('arenas do filtro: uma vez cada, em ordem alfabética', () {
      final arenas = clubSessionArenas([
        _session('a', arenaId: 'vegeton', arenaName: 'Vegeton Beach Club'),
        _session('b', arenaId: 'goyaz', arenaName: 'Arena Goyaz'),
        _session('c', arenaId: 'vegeton', arenaName: 'Vegeton Beach Club'),
      ]);

      expect(arenas.map((a) => a.name), ['Arena Goyaz', 'Vegeton Beach Club']);
    });
  });

  group('rótulos do card', () {
    test('quando: "Hoje" no dia de hoje, dia da semana nos outros', () {
      expect(
        clubDiscoveryWhenLabel(
          _session('h',
              date: '2026-12-11', startTime: '19:00', endTime: '22:00'),
          now: now,
        ),
        'Hoje · 19h às 22h',
      );
      expect(
        clubDiscoveryWhenLabel(_session('s'), now: now),
        'Sáb 12/12 · 9h às 13h',
      );
    });

    test('duração do jogo', () {
      expect(clubSessionDurationLabel(_session('a')), '4h de jogo');
      expect(
        clubSessionDurationLabel(
          _session('b', startTime: '19:00', endTime: '20:30'),
        ),
        '1h30 de jogo',
      );
      expect(
        clubSessionDurationLabel(
          _session('c', startTime: '22:00', endTime: '01:00'),
        ),
        '3h de jogo',
      );
      expect(
        clubSessionDurationLabel(
          _session('d', startTime: '19:00', endTime: '19:45'),
        ),
        '45min de jogo',
      );
      expect(
        clubSessionDurationLabel(_session('e', startTime: '', endTime: '')),
        isNull,
      );
    });

    test('quadras: plural, singular e sem quadra', () {
      expect(clubSessionCourtsLabel(_session('a')), '4 quadras');
      expect(
          clubSessionCourtsLabel(_session('b', courtIds: ['c1'])), '1 quadra');
      expect(clubSessionCourtsLabel(_session('c', courtIds: [])), isNull);
    });

    test('inscritos contam confirmados e PIX pendente', () {
      final s = _session('a', confirmed: 10, pending: 2);

      expect(clubSessionEnrolledLabel(s), '12/24 inscritos');
      expect(clubSessionListLabel(s), '12/24 atletas na lista');
    });

    test('poucas vagas a partir de 4; lista cheia não conta', () {
      expect(clubSessionHasFewSpots(_session('a', confirmed: 20)), isTrue);
      expect(clubSessionHasFewSpots(_session('b', confirmed: 19)), isFalse);
      expect(clubSessionHasFewSpots(_session('c', confirmed: 24)), isFalse);
    });

    test('contagem de sessões', () {
      expect(clubSessionsCountLabel(1), '1 sessão disponível');
      expect(clubSessionsCountLabel(4), '4 sessões disponíveis');
    });
  });

  group('participação', () {
    test('na lista é confirmado ou pagando; cancelado e expirado não', () {
      final ids = activeClubSessionIds([
        _participant('me', sessionId: 'a'),
        _participant('me', sessionId: 'b', status: 'pending_payment'),
        _participant('me', sessionId: 'c', status: 'canceled_refunded'),
        _participant('me', sessionId: 'd', status: 'expired'),
      ]);

      expect(ids, {'a', 'b'});
    });

    test('rostos: só ativos, com foto primeiro, no máximo 3', () {
      final faces = clubListFaces([
        _participant('sem-foto'),
        _participant('cancelado', status: 'canceled', photo: 'x'),
        _participant('foto1', photo: 'https://f/1'),
        _participant('foto2', photo: 'https://f/2'),
        _participant('pagando', status: 'pending_payment'),
      ]);

      expect(faces.map((p) => p.athleteId), ['foto1', 'foto2', 'sem-foto']);
    });
  });
}
