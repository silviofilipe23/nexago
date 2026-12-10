import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/arenas/domain/arena_detail_facts_logic.dart';

void main() {
  group('arenaRatingFact', () {
    test('reads the average with a comma and the count in parentheses', () {
      final fact = arenaRatingFact(rating: 4.62, reviewsCount: 24);
      expect(fact.value, '4,6');
      expect(fact.count, '(24)');
    });

    test('a new arena reads "Nova" without a count', () {
      final fact = arenaRatingFact(rating: 0, reviewsCount: 0);
      expect(fact.value, 'Nova');
      expect(fact.count, isNull);
    });

    test('a rating without reviews still reads "Nova"', () {
      expect(arenaRatingFact(rating: 4.5, reviewsCount: 0).value, 'Nova');
    });
  });

  group('arenaCourtsFact', () {
    test('counts courts and the free ones today', () {
      final fact = arenaCourtsFact(totalCourts: 12, freeCourtsToday: 4);
      expect(fact?.value, '12');
      expect(fact?.caption, 'quadras · 4 livres hoje');
    });

    test('singular for one court and one free', () {
      final fact = arenaCourtsFact(totalCourts: 1, freeCourtsToday: 1);
      expect(fact?.caption, 'quadra · 1 livre hoje');
    });

    test('no free court today shows only the courts', () {
      final fact = arenaCourtsFact(totalCourts: 6, freeCourtsToday: 0);
      expect(fact?.caption, 'quadras');
    });

    test('nothing while there are no courts (still loading)', () {
      expect(arenaCourtsFact(totalCourts: 0, freeCourtsToday: 0), isNull);
    });
  });
}
