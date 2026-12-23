import '../data/tournament_inscriptions_repository.dart';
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

/// Inscrição do atleta na categoria [categoryId], gravada pelo id ou pelo nome.
///
/// A chave legada passa por [offerForCategoryKey] em vez de comparar o nome
/// direto: com duas categorias de mesmo nome, a inscrição conta em uma só.
UserCategoryRegistration? registrationForCategory({
  required TournamentUserRegistrationsByCategory registrations,
  required List<TournamentCategoryOffer> offers,
  required String categoryId,
}) {
  final byId = registrations[categoryId];
  if (byId != null) return byId;
  for (final MapEntry(:key, :value) in registrations.entries) {
    if (offerForCategoryKey(offers, key)?.id == categoryId) return value;
  }
  return null;
}
