import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../domain/team_profile/team_profile_insights.dart';
import '../../../domain/team_profile/team_public_profile_models.dart';
import 'team_profile_palette.dart';
import 'team_profile_section_parts.dart';

/// Um torneio da equipe: o resultado grande e, ao lado, onde e como foi.
class TeamProfileCampaignRow extends StatelessWidget {
  const TeamProfileCampaignRow({super.key, required this.campaign});

  static const double _resultWidth = 50;

  final TeamCampaignEntry campaign;

  @override
  Widget build(BuildContext context) {
    final palette = TeamProfilePalette.of(context);
    final stage = teamCampaignStage(campaign.resultLabel);
    final where = [
      teamCampaignDateLabel(campaign.playedAt),
      campaign.locationLabel,
    ].where((part) => part.isNotEmpty).join(' · ');

    return Semantics(
      container: true,
      label: [
        campaign.tournamentName,
        if (where.isNotEmpty) where,
        stage.spokenLabel,
        '${campaign.wins} vitórias e ${campaign.losses} derrotas',
      ].join(', '),
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 62),
        child: Row(
          children: [
            SizedBox(
              width: _resultWidth,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  teamCampaignShortLabel(campaign.resultLabel),
                  style: AppTypography.mono(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1.4,
                    color: palette.stage(stage),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    campaign.tournamentName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.soraRegular(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                      height: 20 / 15,
                      color: palette.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Expanded(
                        child: TeamProfileSupportText(where, maxLines: 1),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        campaign.recordLabel,
                        style: AppTypography.mono(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          height: 17 / 12.5,
                          color: palette.softInk,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
