import '../../athlete/domain/athlete_profile.dart';
import 'category_age_eligibility.dart';
import 'category_gender_eligibility.dart';
import 'category_level_eligibility.dart';
import 'registration_shell_logic.dart';
import 'tournament_detail_model.dart';
import 'tournament_discovery_models.dart';

/// Nível, idade e gênero do atleta contra a categoria, no formato que
/// [registrationCategoryStatus] espera.
///
/// [profile] nulo NÃO quer dizer "pode tudo": categoria com idade ou gênero
/// responde bloqueada. Quem chama com o perfil ainda carregando precisa
/// segurar o resultado.
RegistrationEligibilityInput registrationEligibilityFor({
  required TournamentCategoryOffer offer,
  required AthleteProfile? profile,
  required TournamentDetail tournament,
  DateTime? now,
}) {
  final levelRank = CategoryLevelEligibility.athleteLevelRank(
    profile,
    tournamentSport: tournament.sport,
  );
  return RegistrationEligibilityInput(
    levelBlocked: !CategoryLevelEligibility.isCategoryEligibleForLevel(
      offer,
      levelRank,
    ),
    belowMinLevel:
        CategoryLevelEligibility.categoryLevelRank(offer) >= levelRank &&
        levelRank < CategoryLevelEligibility.categoryMinLevelRank(offer),
    ageEligibility: CategoryAgeEligibility.evaluate(
      offer,
      profile,
      tournamentStart: tournament.startDate,
      now: now,
    ),
    genderBlocked: !CategoryGenderEligibility.isCategoryEligibleForAthlete(
      offer,
      profile,
    ),
  );
}
