import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/arenas/domain/arena_detail_reviews_logic.dart';
import 'package:nexago_app/features/athlete/domain/arena_reputation.dart';
import 'package:nexago_app/features/athlete/domain/arena_review.dart';

ArenaReview _review(
  String id, {
  int rating = 5,
  String? comment,
  DateTime? at,
}) {
  return ArenaReview(
    id: id,
    arenaId: 'a1',
    userId: 'u-$id',
    bookingId: 'b-$id',
    rating: rating,
    comment: comment,
    createdAt: at,
    likesCount: 0,
    reported: false,
  );
}

ArenaReputation _reputation({
  double average = 4.5,
  int count = 10,
  List<int> stars = const [0, 0, 1, 3, 6],
}) {
  return ArenaReputation(
    arenaId: 'a1',
    ratingAverage: average,
    reviewsCount: count,
    star1: stars[0],
    star2: stars[1],
    star3: stars[2],
    star4: stars[3],
    star5: stars[4],
    responseRate: 0,
    avgResponseTimeMinutes: 0,
    score: 0,
  );
}

void main() {
  group('filterArenaReviews', () {
    final reviews = [
      _review('old', rating: 4, comment: 'Boa', at: DateTime(2026, 1, 1)),
      _review('new', rating: 5, at: DateTime(2026, 3, 1)),
      _review('mid', rating: 5, comment: '  ', at: DateTime(2026, 2, 1)),
      _review('top', rating: 5, comment: 'Ótima', at: DateTime(2026, 2, 15)),
    ];

    test('recent keeps every review, newest first', () {
      final result = filterArenaReviews(reviews, ArenaReviewsFilter.recent);

      expect(result.map((r) => r.id), ['new', 'top', 'mid', 'old']);
    });

    test('with comment drops reviews whose comment is blank', () {
      final result =
          filterArenaReviews(reviews, ArenaReviewsFilter.withComment);

      expect(result.map((r) => r.id), ['top', 'old']);
    });

    test('five stars keeps only rating 5', () {
      final result = filterArenaReviews(reviews, ArenaReviewsFilter.fiveStars);

      expect(result.map((r) => r.id), ['new', 'top', 'mid']);
    });

    test('reviews without date go last, tie broken by id', () {
      final result = filterArenaReviews(
        [_review('b'), _review('a'), _review('c', at: DateTime(2026))],
        ArenaReviewsFilter.recent,
      );

      expect(result.map((r) => r.id), ['c', 'a', 'b']);
    });
  });

  group('arenaReviewsSummary', () {
    test('uses the reputation average, count and distribution', () {
      final summary = arenaReviewsSummary(
        reputation: _reputation(),
        reviews: const [],
      );

      expect(summary, isNotNull);
      expect(summary!.average, 4.5);
      expect(summary.count, 10);
      expect(summary.shareOf(5), closeTo(0.6, 1e-9));
      expect(summary.shareOf(4), closeTo(0.3, 1e-9));
      expect(summary.shareOf(1), 0);
    });

    test('reputation without distribution takes the shares from reviews', () {
      final summary = arenaReviewsSummary(
        reputation: _reputation(stars: const [0, 0, 0, 0, 0]),
        reviews: [_review('x', rating: 4), _review('y', rating: 4)],
      );

      expect(summary!.count, 10);
      expect(summary.shareOf(4), 1);
    });

    test('without reputation computes everything from the reviews', () {
      final summary = arenaReviewsSummary(
        reputation: null,
        reviews: [
          _review('x', rating: 5),
          _review('y', rating: 4),
          _review('z', rating: 3),
          _review('w', rating: 4),
        ],
      );

      expect(summary!.average, 4);
      expect(summary.count, 4);
      expect(summary.shareOf(4), 0.5);
      expect(summary.shareOf(3), 0.25);
    });

    test('no reputation and no reviews means no summary', () {
      expect(arenaReviewsSummary(reputation: null, reviews: const []), isNull);
      expect(
        arenaReviewsSummary(
          reputation: _reputation(count: 0),
          reviews: const [],
        ),
        isNull,
      );
    });
  });

  group('labels', () {
    test('average uses a comma and one decimal', () {
      expect(formatArenaRatingAverage(4.75), '4,8');
      expect(formatArenaRatingAverage(5), '5,0');
    });

    test('count is singular for one review', () {
      expect(arenaReviewsCountLabel(1), '1 avaliação');
      expect(arenaReviewsCountLabel(126), '126 avaliações');
    });
  });
}
