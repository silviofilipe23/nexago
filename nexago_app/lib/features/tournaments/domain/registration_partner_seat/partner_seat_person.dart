import '../../../../core/profiles/app_user_profile.dart';
import '../../../../core/text/safe_display_text.dart';
import '../../../athlete/domain/athlete_profile_options.dart';
import '../category_level_eligibility.dart';
import '../partner_search_logic.dart';

/// Quem pode sentar no lugar aberto, como a lista mostra.
class PartnerSeatPerson {
  const PartnerSeatPerson({
    required this.userId,
    required this.name,
    required this.initials,
    this.photoUrl,
    this.details,
    this.levelLabel,
    this.pendencyLabel,
  });

  /// [tournamentSport] diz qual nível mostrar; [requiredGender] é a tag que a
  /// categoria pede de quem entra (`requiredPartnerGenderTag`).
  factory PartnerSeatPerson.of(
    AppUserProfile profile, {
    required String tournamentSport,
    required String? requiredGender,
  }) {
    final name = _displayName(profile);
    return PartnerSeatPerson(
      userId: profile.uid,
      name: name,
      initials: initialsFromDisplayName(name),
      photoUrl: appUserProfilePhotoUrl(profile),
      details: _details(profile, name),
      levelLabel: _levelLabel(profile, tournamentSport),
      pendencyLabel: partnerGenderPendencyLabel(profile, requiredGender),
    );
  }

  final String userId;
  final String name;
  final String initials;
  final String? photoUrl;

  /// "Marina Costa Ribeiro · Florianópolis, SC". Nunca o e-mail.
  final String? details;

  /// Só informação: não barra nem avisa nada.
  final String? levelLabel;

  /// "Sem gênero no perfil".
  final String? pendencyLabel;

  String get firstName => partnerSeatFirstName(name);

  static String _displayName(AppUserProfile profile) => sanitizeUtf16(
    readableNicknameCandidate(profile.nickname) ??
        readableNameCandidate(profile.fullName) ??
        'Atleta',
  );

  static String? _details(AppUserProfile profile, String name) {
    final fullName = readableNameCandidate(profile.fullName);
    final parts = [
      if (fullName != null && fullName != name) sanitizeUtf16(fullName),
      // Perfil fechado: nome e foto seguem públicos, o resto não.
      if (!profile.isProfilePrivate) ?_place(profile),
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  static String? _place(AppUserProfile profile) {
    final parts = [
      profile.city?.trim() ?? '',
      profile.state?.trim() ?? '',
    ].where((part) => part.isNotEmpty);
    return parts.isEmpty ? null : parts.join(', ');
  }

  static String? _levelLabel(AppUserProfile profile, String tournamentSport) {
    if (profile.isProfilePrivate) return null;
    final sport = CategoryLevelEligibility.tournamentSportToLevelSportCode(
      tournamentSport,
    );
    final rank =
        CategoryLevelEligibility.levelRank(
          profile.levelsBySportFirestore[sport],
        ) ??
        CategoryLevelEligibility.levelRank(profile.level);
    return rank == null ? null : AthleteProfileOptions.labelForRank(rank);
  }
}

/// "Mari Costa" dá "Mari".
String partnerSeatFirstName(String name) =>
    name.trim().split(RegExp(r'\s+')).first;
