import '../../athlete/domain/arena_reputation.dart';
import '../../athlete/domain/arena_review.dart';

/// Filtros da aba Avaliações do perfil da arena.
enum ArenaReviewsFilter {
  recent('Mais recentes'),
  withComment('Com comentário'),
  fiveStars('5 estrelas');

  const ArenaReviewsFilter(this.label);

  final String label;
}

/// Avaliações que passam no [filter], da mais nova à mais antiga. Sem data vai
/// para o fim; empate desfeito pelo id para a ordem não pular entre builds.
List<ArenaReview> filterArenaReviews(
  List<ArenaReview> reviews,
  ArenaReviewsFilter filter,
) {
  final kept = switch (filter) {
    ArenaReviewsFilter.recent => reviews,
    ArenaReviewsFilter.withComment =>
      reviews.where((r) => (r.comment?.trim() ?? '').isNotEmpty),
    ArenaReviewsFilter.fiveStars => reviews.where((r) => r.rating == 5),
  };
  final sorted = [...kept]..sort(_newestFirst);
  return List.unmodifiable(sorted);
}

int _newestFirst(ArenaReview a, ArenaReview b) {
  final aMs = a.createdAt?.millisecondsSinceEpoch ?? -1;
  final bMs = b.createdAt?.millisecondsSinceEpoch ?? -1;
  if (aMs != bMs) return bMs.compareTo(aMs);
  return a.id.compareTo(b.id);
}

/// Nota média, total e fatia (0–1) de cada nota, para o resumo da aba.
class ArenaReviewsSummary {
  const ArenaReviewsSummary({
    required this.average,
    required this.count,
    required Map<int, double> shares,
  }) : _shares = shares;

  final double average;
  final int count;
  final Map<int, double> _shares;

  /// Fatia das avaliações com [star] estrelas, de 0 a 1.
  double shareOf(int star) => _shares[star] ?? 0;
}

/// Resumo da aba Avaliações. A reputação consolidada (`arena_reputation`) vale
/// primeiro; sem distribuição nela, as fatias saem das avaliações carregadas.
/// `null` = a arena ainda não tem avaliação.
ArenaReviewsSummary? arenaReviewsSummary({
  required ArenaReputation? reputation,
  required List<ArenaReview> reviews,
}) {
  if (reputation != null && reputation.reviewsCount > 0) {
    final starsTotal = [
      for (var star = 1; star <= 5; star++) reputation.starCount(star),
    ].fold<int>(0, (a, b) => a + b);
    return ArenaReviewsSummary(
      average: reputation.ratingAverage,
      count: reputation.reviewsCount,
      shares: starsTotal > 0
          ? {
              for (var star = 1; star <= 5; star++)
                star: reputation.starCount(star) / starsTotal,
            }
          : _sharesFromReviews(reviews),
    );
  }
  if (reviews.isEmpty) return null;
  final sum = reviews.fold<int>(0, (a, r) => a + r.rating);
  return ArenaReviewsSummary(
    average: sum / reviews.length,
    count: reviews.length,
    shares: _sharesFromReviews(reviews),
  );
}

Map<int, double> _sharesFromReviews(List<ArenaReview> reviews) {
  if (reviews.isEmpty) return const {};
  return {
    for (var star = 1; star <= 5; star++)
      star: reviews.where((r) => r.rating == star).length / reviews.length,
  };
}

/// "4,8": uma casa, vírgula decimal.
String formatArenaRatingAverage(double average) =>
    average.toStringAsFixed(1).replaceAll('.', ',');

/// "1 avaliação" / "126 avaliações".
String arenaReviewsCountLabel(int count) =>
    count == 1 ? '1 avaliação' : '$count avaliações';
