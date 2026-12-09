import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/arenas/domain/arena_search_card_slots.dart';
import 'package:nexago_app/features/arenas/domain/arena_slot.dart';

ArenaSlot _slot(String court, String start) {
  final h = int.parse(start.substring(0, 2)) + 1;
  return ArenaSlot(
    id: '$court-$start',
    arenaId: 'a1',
    courtId: court,
    date: DateTime(2030, 11, 8),
    startTime: start,
    endTime: '${h.toString().padLeft(2, '0')}:00',
    rawStatus: 'available',
  );
}

List<String> _labels(List<ArenaSlot> slots) =>
    [for (final s in slots) '${s.courtId} ${s.startTime}'];

void main() {
  group('arenaSearchCardSlots', () {
    test('no picked slot means nothing to show', () {
      expect(
        arenaSearchCardSlots(available: [_slot('q1', '18:00')], picked: null),
        isEmpty,
      );
    });

    test('starts at the picked time and goes forward in order', () {
      final available = [
        _slot('q1', '20:00'),
        _slot('q1', '08:00'),
        _slot('q1', '19:00'),
        _slot('q1', '21:00'),
      ];
      expect(
        _labels(
            arenaSearchCardSlots(available: available, picked: available[2])),
        ['q1 19:00', 'q1 20:00', 'q1 21:00'],
      );
    });

    test('one entry per start time, keeping the picked court for its time', () {
      final available = [
        _slot('q1', '19:00'),
        _slot('q2', '19:00'),
        _slot('q2', '20:00'),
        _slot('q3', '20:00'),
      ];
      expect(
        _labels(
            arenaSearchCardSlots(available: available, picked: available[1])),
        ['q2 19:00', 'q2 20:00'],
      );
    });

    test('other times take the first court that has them', () {
      final available = [
        _slot('q1', '19:00'),
        _slot('q3', '20:00'),
        _slot('q2', '20:00'),
      ];
      expect(
        _labels(
            arenaSearchCardSlots(available: available, picked: available[0])),
        ['q1 19:00', 'q3 20:00'],
      );
    });

    test('stops at the limit', () {
      final available = [
        for (var h = 8; h < 22; h++)
          _slot('q1', '${h.toString().padLeft(2, '0')}:00'),
      ];
      final shown = arenaSearchCardSlots(
        available: available,
        picked: available.first,
        max: 3,
      );
      expect(_labels(shown), ['q1 08:00', 'q1 09:00', 'q1 10:00']);
      expect(
        arenaSearchCardSlots(available: available, picked: available.first),
        hasLength(arenaSearchCardSlotsMax),
      );
    });
  });
}
