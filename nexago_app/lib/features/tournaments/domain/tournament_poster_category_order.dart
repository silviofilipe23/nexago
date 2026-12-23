/// Em que ordem as categorias aparecem para este atleta, e o que a seção diz
/// sobre elas.
library;

import '../../athlete/domain/athlete_profile.dart';
import '../../athlete/domain/athlete_profile_options.dart';
import 'category_level_eligibility.dart';
import 'category_level_identity.dart';
import 'tournament_detail_logic.dart';
import 'tournament_discovery_models.dart';
import 'tournament_poster_models.dart';

/// Pela situação do atleta; dentro de cada faixa vale a ordem do organizador.
List<PosterCategory> inAthleteOrder(List<PosterCategory> categories) => [
  for (final standing in PosterCategoryStanding.values)
    ...categories.where((category) => category.standing == standing),
];

/// A categoria do nível do atleta entre as [playable] (na ordem do
/// organizador): a de teto mais próximo do rank dele.
///
/// Nula quando não dá para afirmar: atleta sem nível, categoria sem nível
/// declarado ou "Livre", e teto de outra família. Quem é Intermediário pode
/// jogar a Open, mas ela não é a do nível dele.
TournamentCategoryOffer? offerOfAthleteLevel(
  Iterable<TournamentCategoryOffer> playable, {
  required AthleteProfile profile,
  required String sport,
}) {
  final rank = CategoryLevelEligibility.declaredAthleteLevelRank(
    profile,
    tournamentSport: sport,
  );
  if (rank == null) return null;
  final sameLevel = playable.where((offer) => _isOfFamily(offer, rank));
  if (sameLevel.isEmpty) return null;
  final nearest = sameLevel
      .map(CategoryLevelEligibility.categoryLevelRank)
      .reduce((a, b) => a < b ? a : b);
  final tied = [
    for (final offer in sameLevel)
      if (CategoryLevelEligibility.categoryLevelRank(offer) == nearest) offer,
  ];
  if (tied.length == 1) return tied.single;
  return tied.where(_hasSingleGender).firstOrNull;
}

/// "Intermediário 1" é da família "Intermediário".
bool _isOfFamily(TournamentCategoryOffer offer, int athleteRank) =>
    CategoryLevelEligibility.levelRank(offer.level) != null &&
    AthleteProfileOptions.labelForRank(
      athleteRank,
    ).startsWith(categoryLevelFamilyLabel(categoryLevelFamily(offer)));

bool _hasSingleGender(TournamentCategoryOffer offer) =>
    switch (tournamentCategoryGenderTag(offer)) {
      'MASCULINO' || 'FEMININO' => true,
      _ => false,
    };

/// A linha de apoio da seção, para [categories] já na ordem do atleta.
String? posterCategoriesHint(
  List<PosterCategory> categories, {
  required bool athleteKnown,
  required bool isRegistrationOpen,
}) {
  final count = categories.where((category) => category.selectable).length;
  if (!athleteKnown) {
    return count > 0 ? 'Escolha a sua para se inscrever.' : null;
  }
  if (count == 0) {
    // Quem já está em uma, ou chegou fora do prazo, não precisa desta notícia.
    final isNews =
        categories.isNotEmpty &&
        isRegistrationOpen &&
        !categories.any((category) => category.isMine);
    return isNews ? 'Nenhuma está aberta para você.' : null;
  }
  // Inscrição e vaga liberada passam na frente: aí a frase seria falsa.
  final isLevelFirst =
      categories.first.standing == PosterCategoryStanding.myLevel;
  return [
    'Você pode entrar em $count.',
    if (isLevelFirst) 'A do seu nível vem primeiro.',
  ].join(' ');
}
