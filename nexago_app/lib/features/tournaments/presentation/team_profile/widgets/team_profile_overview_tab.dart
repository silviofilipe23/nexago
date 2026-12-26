import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/ui/nexa_skeleton.dart';
import '../../../domain/team_profile/team_profile_insights.dart';
import '../../../domain/team_profile/team_public_profile_logic.dart';
import '../../../domain/team_profile/team_public_profile_models.dart';
import '../../widgets/tournament_poster/poster_atoms.dart';
import 'team_profile_athletes_section.dart';
import 'team_profile_campaign_row.dart';
import 'team_profile_form_section.dart';
import 'team_profile_numbers.dart';
import 'team_profile_palette.dart';
import 'team_profile_section_parts.dart';

/// Visão geral: números, elenco, fase atual e as últimas campanhas.
class TeamProfileOverviewTab extends StatelessWidget {
  const TeamProfileOverviewTab({
    super.key,
    required this.profile,
    required this.history,
    required this.onOpenHistory,
  });

  static const int _previewCount = 5;
  static const double _titleHeight = 44;

  final TeamPublicProfile profile;
  final TeamProfileHistoryView history;
  final VoidCallback onOpenHistory;

  @override
  Widget build(BuildContext context) {
    final formed = formatTeamFormedLabel(profile.team.createdAt);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        _inset(TeamProfileNumbers(history: history)),
        const SizedBox(height: 20),
        TeamProfileAthletesSection(profile: profile),
        if (!history.form.isEmpty) ...[
          const SizedBox(height: 26),
          _inset(TeamProfileFormSection(form: history.form)),
        ] else if (history.isLoading) ...[
          const SizedBox(height: 26),
          _inset(
            const TeamProfileSkeletonGroup(
              child: NexaSkeleton(
                height: 48,
                radius: BorderRadius.all(Radius.circular(14)),
              ),
            ),
          ),
        ],
        const SizedBox(height: 18),
        _inset(
          // O alvo de "Ver as N" tem 44, mais que a linha do título: passa por
          // cima do respiro da primeira campanha em vez de empurrá-la.
          Stack(
            children: [
              Padding(
                padding: const EdgeInsets.only(top: _titleHeight - 9),
                child: _campaigns(),
              ),
              SizedBox(
                height: _titleHeight,
                child: Center(child: _campaignsTitle()),
              ),
            ],
          ),
        ),
        if (formed.isNotEmpty) ...[
          const SizedBox(height: 18),
          _inset(TeamProfileSupportText('Equipe formada em $formed')),
        ],
      ],
    );
  }

  Widget _campaignsTitle() {
    final count = history.campaigns.length;
    return TeamProfileSectionTitle(
      'Campanhas',
      trailing: count > _previewCount
          ? _SeeAll(count: count, onTap: onOpenHistory)
          : null,
    );
  }

  Widget _campaigns() {
    if (history.isLoading) return const TeamProfileRowsSkeleton();
    if (!history.isReady) {
      return _note(TeamProfileNote.historyFailed);
    }
    if (history.campaigns.isEmpty) {
      return _note('Nenhuma campanha registrada ainda.');
    }
    return Column(
      children: [
        for (final campaign in history.campaigns.take(_previewCount))
          TeamProfileCampaignRow(campaign: campaign),
      ],
    );
  }

  static Widget _note(String text) => Padding(
    padding: const EdgeInsets.only(top: 9),
    child: TeamProfileNote(text),
  );

  static Widget _inset(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: kTeamProfileGutter),
    child: child,
  );
}

/// "Ver as 7": alvo de 44 sem empurrar o título, que tem 24.
class _SeeAll extends StatelessWidget {
  const _SeeAll({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PosterPressable(
    semanticLabel: 'Ver as $count campanhas',
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 13, 0, 13),
      child: Text(
        'Ver as $count',
        style: AppTypography.soraRegular(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: TeamProfilePalette.of(context).accent,
        ),
      ),
    ),
  );
}
