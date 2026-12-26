import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../domain/team_profile/team_profile_insights.dart';
import 'team_profile_campaign_row.dart';
import 'team_profile_palette.dart';
import 'team_profile_reach_chart.dart';
import 'team_profile_section_parts.dart';

/// Histórico: o gráfico de até onde a equipe chegou e as campanhas por ano.
class TeamProfileHistoryTab extends StatelessWidget {
  const TeamProfileHistoryTab({super.key, required this.history});

  final TeamProfileHistoryView history;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      kTeamProfileGutter,
      14,
      kTeamProfileGutter,
      0,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: _sections(TeamProfilePalette.of(context)),
    ),
  );

  List<Widget> _sections(TeamProfilePalette palette) {
    if (history.isLoading) {
      return const [TeamProfileRowsSkeleton(count: 5)];
    }
    if (!history.isReady) {
      return const [TeamProfileNote(TeamProfileNote.historyFailed)];
    }
    final campaigns = history.campaigns;
    if (campaigns.isEmpty) {
      return const [TeamProfileNote('Histórico vazio por enquanto.')];
    }
    final points = buildTeamReachPoints(campaigns);
    final years = groupTeamCampaignsByYear(campaigns);
    return [
      // Um ponto só não é um caminho: o gráfico começa no segundo torneio.
      if (points.length > 1) ...[
        TeamProfileSectionTitle(
          'Até onde chegou',
          trailing: Text(
            _titlesLabel(history.stats.titles, campaigns.length),
            style: AppTypography.soraRegular(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: history.stats.titles > 0 ? palette.gold : palette.muted,
            ),
          ),
        ),
        const SizedBox(height: 6),
        TeamProfileReachChart(points: points),
        if (points.length < campaigns.length) ...[
          const SizedBox(height: 6),
          TeamProfileSupportText(
            'No gráfico, os ${points.length} torneios mais recentes.',
          ),
        ],
        const SizedBox(height: 20),
      ],
      for (final (i, year) in years.indexed) ...[
        if (i > 0) const SizedBox(height: 20),
        _YearTitle(year: year),
        const SizedBox(height: 2),
        for (final campaign in year.campaigns)
          TeamProfileCampaignRow(campaign: campaign),
      ],
    ];
  }

  static String _titlesLabel(int titles, int tournaments) {
    final won = switch (titles) {
      0 => 'Sem título',
      1 => '1 título',
      _ => '$titles títulos',
    };
    return '$won em $tournaments torneios';
  }
}

class _YearTitle extends StatelessWidget {
  const _YearTitle({required this.year});

  final TeamCampaignYear year;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.baseline,
    textBaseline: TextBaseline.alphabetic,
    children: [
      Expanded(
        child: Semantics(
          header: true,
          child: Text(
            year.title,
            style: AppTypography.mono(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
              height: 26 / 20,
              color: TeamProfilePalette.of(context).ink,
            ),
          ),
        ),
      ),
      TeamProfileSupportText(year.countLabel),
    ],
  );
}
