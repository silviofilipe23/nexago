import '../../../../../core/profiles/app_user_profile.dart';
import '../../../../../core/text/safe_display_text.dart';
import '../../../domain/athlete_display_name.dart';
import '../../../domain/athlete_profile.dart';
import '../../../domain/athlete_public_profile_models.dart';
import '../../../domain/sand_rank/sand_rank_catalog.dart';
import '../../../domain/sand_rank/sand_rank_models.dart';

/// O que a capa mostra do atleta, já resolvido.
class PublicProfileIdentity {
  const PublicProfileIdentity({
    required this.profile,
    required this.ranking,
    this.followers = 0,
    this.following = 0,
    this.partners = const [],
    this.sandRank,
    this.sandRankFrameId,
  });

  final AthleteProfile profile;
  final AthletePublicRankingSnapshot ranking;
  final int followers;
  final int following;
  final List<AthletePublicPartnerEntry> partners;

  /// Elo público do atleta; `null` oculta pílula e emblema.
  final PublicSandRank? sandRank;

  /// Moldura equipada: anel ao redor do avatar.
  final String? sandRankFrameId;

  /// O título: apelido e, sem ele, o nome completo.
  String get name => athleteDisplayName(profile);

  /// "Nome completo · Cidade · UF", sem o que faltar.
  String get caption => sanitizeUtf16(
        [
          ?_fullName,
          if (athleteLocationLabel(profile) case final place
              when place.isNotEmpty)
            place,
        ].join(' · '),
      );

  /// Nome completo, só quando não repete o título.
  String? get _fullName {
    final full = readableNameCandidate(athleteSecondaryLine(profile));
    // O título já vem sanitizado: compara igual com igual.
    return full == null || sanitizeUtf16(full) == name ? null : full;
  }

  String get initials => athleteInitials(profile);

  int? get rank => ranking.hasRank ? ranking.rank : null;

  SandRankStep? get elo => switch (sandRank) {
        final rank? => sandRankStepByTrackIndex(rank.trackIndex),
        null => null,
      };

  String? get coverPhotoUrl => _filled(profile.coverPhotoUrl);
  String? get avatarUrl => _filled(profile.avatarUrl);

  /// A foto de perfil abre na primeira posição e o deslize segue para os
  /// destaques. Sem foto não há o que ampliar, nem os destaques, que abririam
  /// como se fossem a foto do atleta.
  List<String> get avatarGallery => switch (avatarUrl) {
        final url? => [url, ...profile.highlightPhotoUrls],
        null => const [],
      };

  static String? _filled(String? url) {
    final trimmed = url?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }
}
