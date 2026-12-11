import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/location/user_location_snapshot.dart';
import 'package:nexago_app/features/arenas/domain/arena_club_session.dart';
import 'package:nexago_app/features/arenas/domain/arena_list_item.dart';
import 'package:nexago_app/features/arenas/domain/club_discovery_filters.dart';
import 'package:nexago_app/features/arenas/domain/club_sessions_discovery_logic.dart';

ArenaClubSession _session(
  String id, {
  String arenaId = 'vegeton',
  String startTime = '09:00',
  double price = 5,
  int capacity = 24,
  int confirmed = 0,
  bool onsite = true,
}) {
  return ArenaClubSession(
    id: id,
    clubId: 'club-$id',
    arenaId: arenaId,
    arenaName: 'Arena $arenaId',
    clubName: 'Clubinho',
    date: '2026-12-12',
    startTime: startTime,
    endTime: '23:00',
    courtIds: const ['c1'],
    courtNames: const [],
    capacity: capacity,
    priceReais: price,
    cancelWindowHours: 2,
    allowOnsitePayment: onsite,
    confirmedCount: confirmed,
    pendingCount: 0,
    status: 'scheduled',
    source: 'series',
  );
}

ArenaListItem _arena(String id, {double? lat, double? lng}) => ArenaListItem(
      id: id,
      name: 'Arena $id',
      locationLabel: 'Goiânia · GO',
      pricePerHourReais: 100,
      latitude: lat,
      longitude: lng,
    );

List<String> _ids(
  List<ArenaClubSession> sessions,
  ClubDiscoveryFilters filters, {
  Map<String, double>? distances,
}) =>
    filterClubSessions(sessions, filters: filters, distancesKm: distances)
        .map((s) => s.id)
        .toList();

void main() {
  group('período pelo horário de início', () {
    test('manhã antes de 12h, tarde até 18h, noite a partir das 18h', () {
      expect(clubSessionPeriod(_session('a', startTime: '06:00')),
          ClubDayPeriod.morning);
      expect(clubSessionPeriod(_session('b', startTime: '11:59')),
          ClubDayPeriod.morning);
      expect(clubSessionPeriod(_session('c', startTime: '12:00')),
          ClubDayPeriod.afternoon);
      expect(clubSessionPeriod(_session('d', startTime: '17:30')),
          ClubDayPeriod.afternoon);
      expect(clubSessionPeriod(_session('e', startTime: '18:00')),
          ClubDayPeriod.evening);
      expect(clubSessionPeriod(_session('f', startTime: '')), isNull);
    });

    test('filtra pelo período', () {
      final sessions = [
        _session('manha', startTime: '09:00'),
        _session('tarde', startTime: '14:00'),
        _session('noite', startTime: '19:00'),
      ];

      expect(
        _ids(sessions,
            const ClubDiscoveryFilters(period: ClubDayPeriod.evening)),
        ['noite'],
      );
    });
  });

  group('distância', () {
    test('sem posição do aparelho não há distâncias', () {
      final arenas = [_arena('a', lat: -16.68, lng: -49.25)];

      expect(clubArenaDistancesKm(arenas, null), isNull);
      expect(
        clubArenaDistancesKm(
          arenas,
          const UserLocationSnapshot(source: UserLocationSource.profile),
        ),
        isNull,
      );
    });

    test('calcula só para arenas com coordenadas', () {
      final distances = clubArenaDistancesKm(
        [
          _arena('perto', lat: -16.68, lng: -49.25),
          _arena('sem-mapa'),
        ],
        const UserLocationSnapshot(
          source: UserLocationSource.gps,
          latitude: -16.68,
          longitude: -49.26,
        ),
      );

      expect(distances!.keys, ['perto']);
      expect(distances['perto'], closeTo(1.07, 0.05));
    });

    test('mantém arenas dentro do raio; sem distância conhecida fica de fora',
        () {
      final sessions = [
        _session('perto', arenaId: 'a'),
        _session('longe', arenaId: 'b'),
        _session('sem-mapa', arenaId: 'c'),
      ];
      const filters = ClubDiscoveryFilters(maxKm: 10);

      expect(
        _ids(sessions, filters, distances: {'a': 3.2, 'b': 18}),
        ['perto'],
      );
      expect(_ids(sessions, filters), isEmpty);
    });
  });

  group('outros filtros', () {
    test('preço até o teto, inclusive', () {
      final sessions = [
        _session('cinco', price: 5),
        _session('dez', price: 10),
        _session('quinze', price: 15),
      ];

      expect(
        _ids(sessions, const ClubDiscoveryFilters(maxPriceReais: 10)),
        ['cinco', 'dez'],
      );
    });

    test('só com vagas esconde as listas cheias', () {
      final sessions = [
        _session('aberto', confirmed: 10),
        _session('cheio', confirmed: 24),
      ];

      expect(
        _ids(sessions, const ClubDiscoveryFilters(onlyWithSpots: true)),
        ['aberto'],
      );
    });

    test('pagar na arena deixa só quem aceita', () {
      final sessions = [
        _session('aceita'),
        _session('so-pix', onsite: false),
      ];

      expect(
        _ids(sessions, const ClubDiscoveryFilters(payAtArena: true)),
        ['aceita'],
      );
    });

    test('filtros se somam', () {
      final sessions = [
        _session('ok', arenaId: 'a', startTime: '19:00', price: 10),
        _session('caro', arenaId: 'a', startTime: '19:00', price: 40),
        _session('manha', arenaId: 'a', startTime: '08:00', price: 10),
        _session('outra', arenaId: 'b', startTime: '19:00', price: 10),
      ];

      expect(
        _ids(
          sessions,
          const ClubDiscoveryFilters(
            arenaId: 'a',
            period: ClubDayPeriod.evening,
            maxPriceReais: 20,
          ),
        ),
        ['ok'],
      );
    });
  });

  group('estado dos filtros', () {
    test('conta os ligados e limpa cada um', () {
      final filters = ClubDiscoveryFilters.none
          .withArena('a')
          .withMaxKm(5)
          .withPeriod(ClubDayPeriod.morning)
          .withMaxPrice(20)
          .withOnlyWithSpots(true)
          .withPayAtArena(true);

      expect(filters.activeCount, 6);
      expect(
        filters
            .withArena(null)
            .withMaxKm(null)
            .withPeriod(null)
            .withMaxPrice(null)
            .withOnlyWithSpots(false)
            .withPayAtArena(false),
        ClubDiscoveryFilters.none,
      );
      expect(ClubDiscoveryFilters.none.isEmpty, isTrue);
    });

    test('rótulos', () {
      expect(clubDistanceLabel(5), 'Até 5 km');
      expect(clubPriceCapLabel(20), 'Até R\$ 20');
    });
  });
}
