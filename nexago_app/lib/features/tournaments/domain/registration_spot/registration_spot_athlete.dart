import '../../../../core/profiles/app_user_profile.dart';
import '../../../athlete/domain/athlete_display_name.dart';
import '../../../athlete/domain/athlete_profile.dart';
import '../../../athlete/domain/athlete_profile_options.dart';
import '../category_level_eligibility.dart';
import '../tournament_discovery_models.dart';

/// Quem está se inscrevendo, como a vaga o mostra.
class RegistrationSpotAthlete {
  const RegistrationSpotAthlete({
    required this.name,
    required this.initials,
    this.levelLabel,
    this.fitsCategory = false,
    this.photoUrl,
  });

  /// [profile] nulo (carregando, sem rede) dá [unknown]: a tela não espera.
  factory RegistrationSpotAthlete.of(
    AthleteProfile? profile, {
    required TournamentCategoryOffer category,
    required String tournamentSport,
  }) {
    if (profile == null) return unknown;
    final rank = CategoryLevelEligibility.declaredAthleteLevelRank(
      profile,
      tournamentSport: tournamentSport,
    );
    final photo = profile.avatarUrl?.trim() ?? '';
    return RegistrationSpotAthlete(
      name: _shortName(profile),
      initials: _initials(profile),
      levelLabel: rank == null
          ? null
          : AthleteProfileOptions.labelForRank(rank),
      fitsCategory:
          rank != null &&
          CategoryLevelEligibility.isCategoryEligibleForLevel(category, rank),
      photoUrl: photo.isEmpty ? null : photo,
    );
  }

  static const unknown = RegistrationSpotAthlete(name: 'Você', initials: 'AT');

  final String name;
  final String initials;

  /// `null` quando o nível ainda não é conhecido.
  final String? levelLabel;

  /// O nível cabe na faixa da categoria.
  final bool fitsCategory;
  final String? photoUrl;

  static String _shortName(AthleteProfile profile) {
    final name =
        readableNicknameCandidate(profile.nickname) ??
        athleteShortLabel(profile);
    return name.isEmpty ? unknown.name : name;
  }

  /// O apelido já está escrito embaixo do disco: as iniciais vêm do nome
  /// inteiro ("Bia Martins" dá BM, e não BI).
  static String _initials(AthleteProfile profile) {
    final name =
        readableNameCandidate(profile.name) ??
        athleteDisplayName(profile, fallback: '');
    return name.isEmpty ? unknown.initials : initialsFromDisplayName(name);
  }
}
