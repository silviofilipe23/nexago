import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/arenas/domain/capacity_slots_logic.dart';

CapacityTime _time({int free = 6, int total = 11}) => CapacityTime(
      startTime: '18:00',
      endTime: '21:00',
      freeCourts: free,
      totalCourts: total,
      slotStartTimes: const ['18:00', '19:00', '20:00'],
    );

void main() {
  group('capacityTimeChipSubtitle', () {
    test('a free time shows when the game ends', () {
      expect(capacityTimeChipSubtitle(_time(), selected: false), 'até 21:00');
    });

    test('few courts left shows how many', () {
      expect(
        capacityTimeChipSubtitle(_time(free: 2), selected: false),
        '2 livres',
      );
      expect(
        capacityTimeChipSubtitle(_time(free: 1), selected: false),
        '1 livre',
      );
    });

    test('the chosen time goes back to the end time', () {
      expect(
        capacityTimeChipSubtitle(_time(free: 2), selected: true),
        'até 21:00',
      );
    });

    test('no court left says it is full', () {
      expect(
          capacityTimeChipSubtitle(_time(free: 0), selected: false), 'Lotado');
    });
  });

  group('capacitySelectionSummary', () {
    test('joins sport, duration and price', () {
      expect(
        capacitySelectionSummary(
          sportLabel: 'Vôlei de praia',
          durationLabel: '3h',
          priceLabel: 'R\$ 450',
        ),
        'Vôlei de praia · 3h · R\$ 450',
      );
    });

    test('skips what is missing', () {
      expect(
        capacitySelectionSummary(
          sportLabel: 'Padel',
          durationLabel: '1h',
          priceLabel: null,
        ),
        'Padel · 1h',
      );
      expect(
        capacitySelectionSummary(
          sportLabel: '',
          durationLabel: '1h',
          priceLabel: null,
        ),
        '1h',
      );
    });
  });
}
