/// Rótulos da linha de fatos do topo do perfil da arena (nota ao lado do
/// nome e fichas de preço e quadras).
library;

/// Nota ao lado do nome: "4,6" + "(24)". Sem avaliação, "Nova" sem contagem.
({String value, String? count}) arenaRatingFact({
  required double rating,
  required int reviewsCount,
}) {
  if (reviewsCount <= 0 || rating <= 0) return (value: 'Nova', count: null);
  return (
    value: rating.toStringAsFixed(1).replaceAll('.', ','),
    count: '($reviewsCount)',
  );
}

/// Ficha das quadras: "12" + "quadras · 4 livres hoje". Sem vaga hoje, só
/// "quadras". `null` sem quadra (ainda carregando): não mostra "0 quadras".
({String value, String caption})? arenaCourtsFact({
  required int totalCourts,
  required int freeCourtsToday,
}) {
  if (totalCourts <= 0) return null;
  final courts = totalCourts == 1 ? 'quadra' : 'quadras';
  if (freeCourtsToday <= 0) return (value: '$totalCourts', caption: courts);
  final free = freeCourtsToday == 1
      ? '1 livre hoje'
      : '$freeCourtsToday livres hoje';
  return (value: '$totalCourts', caption: '$courts · $free');
}
