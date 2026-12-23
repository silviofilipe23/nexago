import 'tournament_discovery_models.dart';

/// Oferta apontada por [key]: `categories[].id` primeiro; na falta, o nome,
/// que é o que torneio legado grava no `categoryId` da inscrição.
TournamentCategoryOffer? offerForCategoryKey(
  List<TournamentCategoryOffer> offers,
  String key,
) {
  final wanted = key.trim();
  if (wanted.isEmpty) return null;
  for (final offer in offers) {
    if (offer.id == wanted) return offer;
  }
  for (final offer in offers) {
    if (offer.name == wanted) return offer;
  }
  return null;
}

/// Valor da categoria [categoryId] num mapa do atleta (inscrição, fila) cuja
/// chave é o `categoryId` gravado na inscrição: id ou, no legado, nome.
///
/// A chave legada passa por [offerForCategoryKey] em vez de comparar o nome
/// direto: com duas categorias de mesmo nome, a inscrição conta em uma só.
T? valueForCategory<T extends Object>({
  required Map<String, T> byCategoryKey,
  required List<TournamentCategoryOffer> offers,
  required String categoryId,
}) {
  final byId = byCategoryKey[categoryId];
  if (byId != null) return byId;
  for (final MapEntry(:key, :value) in byCategoryKey.entries) {
    if (offerForCategoryKey(offers, key)?.id == categoryId) return value;
  }
  return null;
}
