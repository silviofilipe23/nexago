import 'package:flutter/material.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../domain/athlete_public_profile_models.dart';
import 'public_profile_about_section.dart';
import 'public_profile_highlights_section.dart';
import 'public_profile_partners_section.dart';
import 'public_profile_professor_widgets.dart';
import 'public_profile_season_section.dart';
import 'public_profile_sports_section.dart';

/// Aba Visão geral. Seção sem dado não aparece.
class PublicProfileOverviewTab extends StatelessWidget {
  const PublicProfileOverviewTab({
    super.key,
    required this.userId,
    required this.ranking,
    required this.sports,
    required this.highlightPhotoUrls,
    required this.bio,
    required this.partners,
    required this.onPartnerTap,
    this.arePartnersHidden = false,
    this.professorSummary,
  });

  final String userId;
  final AthletePublicRankingSnapshot ranking;
  final List<AthletePublicSportEntry> sports;
  final List<String> highlightPhotoUrls;
  final String bio;
  final List<AthletePublicPartnerEntry> partners;
  final ValueChanged<String> onPartnerTap;

  /// O atleta escondeu os parceiros de quem está olhando (professor).
  final bool arePartnersHidden;

  /// Só na visão do professor.
  final Widget? professorSummary;

  @override
  Widget build(BuildContext context) => Padding(
        // O resumo do professor já traz a própria folga.
        padding: EdgeInsets.only(
          top: professorSummary == null ? AppSpacing.md : 0,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (professorSummary case final summary?) ...[
              summary,
              const SizedBox(height: AppSpacing.xl),
            ],
            if (sports.isNotEmpty) ...[
              PublicProfileSportsSection(sports: sports),
              const SizedBox(height: 30),
            ],
            PublicProfileSeasonSection(userId: userId, ranking: ranking),
            PublicProfileHighlightsSection(photoUrls: highlightPhotoUrls),
            PublicProfileAboutSection(bio: bio),
            PublicProfilePartnersSection(
              partners: partners,
              onPartnerTap: onPartnerTap,
            ),
            if (arePartnersHidden)
              const Padding(
                key: Key('public-profile-partners-hidden'),
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.screenH,
                  AppSpacing.xxl,
                  AppSpacing.screenH,
                  0,
                ),
                child: PublicProfileHiddenSection(
                  message: 'Parceiros frequentes ocultos pelo atleta.',
                ),
              ),
          ],
        ),
      );
}
