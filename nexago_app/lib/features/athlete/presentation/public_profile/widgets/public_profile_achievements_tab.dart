import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/router/routes.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../tournament_voting/application/tournament_voting_providers.dart';
import '../../../../tournament_voting/domain/tournament_voting.dart';
import '../../../../tournament_voting/domain/voting_share.dart';
import '../../../domain/athlete_podiums.dart';
import '../../../domain/athlete_public_profile_providers.dart';
import 'public_profile_palette.dart';
import 'public_profile_podium_summary.dart';
import 'public_profile_section_parts.dart';

/// Aba "Conquistas" do perfil público: os pódios do atleta em torneios e os
/// destaques eleitos por votação (um por prêmio).
///
/// São RESULTADOS, não gamificação. As conquistas de XP vivem em
/// `users/{uid}/gamification/**`, que só o dono pode ler — daí esta aba mostrar
/// pódio, que sai de coleções públicas.
class PublicProfileAchievementsTab extends ConsumerWidget {
  const PublicProfileAchievementsTab({super.key, required this.userId});

  final String userId;

  /// O pódio com as contagens (Campeão · Vice · 3º lugar · Destaque).
  static const summaryKey = Key('public-profile-achievements-summary');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Prêmio é extra: carregando ou com erro, conta como nenhum e os pódios
    // seguem iguais.
    final awards = ref.watch(athleteVotingAwardsProvider(userId)).valueOrNull ??
        const <VotingAward>[];
    return ref.watch(athletePodiumsProvider(userId)).when(
          loading: () => const PublicProfileLoading(),
          error: (_, _) => const PublicProfileMessage(
            'Não foi possível carregar as conquistas.',
          ),
          data: (podiums) => podiums.isEmpty && awards.isEmpty
              ? const PublicProfileMessage('Ainda sem pódios em torneios.')
              : _Achievements(podiums: podiums, awards: awards),
        );
  }
}

class _Achievements extends StatelessWidget {
  const _Achievements({required this.podiums, required this.awards});

  final List<AthletePodium> podiums;
  final List<VotingAward> awards;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: AppSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PublicProfilePodiumSummary(
              key: PublicProfileAchievementsTab.summaryKey,
              counts: podiumCounts(podiums),
              awards: awards.length,
            ),
            if (podiums.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xxl),
              const PublicProfileSectionTitle('Pódios'),
              const SizedBox(height: 6),
              for (final podium in podiums) _PodiumRow(podium: podium),
            ],
            if (awards.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xxl),
              const PublicProfileSectionTitle('Eleito por votação'),
              const SizedBox(height: 6),
              for (final award in awards) _AwardRow(award: award),
            ],
          ],
        ),
      );
}

class _PodiumRow extends StatelessWidget {
  const _PodiumRow({required this.podium});

  final AthletePodium podium;

  void _openTournament(BuildContext context) {
    final id = podium.tournamentId.trim();
    if (id.isEmpty) return;
    // Detalhe público do torneio — não o histórico do atleta logado.
    // athleteTournamentDetail só resolve torneios da campanha do viewer.
    context.pushNamed(
      AppRouteNames.tournamentDetail,
      pathParameters: {'tournamentId': id},
    );
  }

  @override
  Widget build(BuildContext context) {
    final tone = PublicProfilePalette.of(context).place(podium.place);
    final category = podium.categoryName?.trim() ?? '';
    return _ResultRow(
      disc: PublicProfileDisc(
        color: tone.fill,
        child: Text(
          '${podium.place}º',
          textScaler: TextScaler.noScaling,
          style: AppTypography.mono(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            letterSpacing: -1,
            color: PublicProfilePalette.onFill,
          ),
        ),
      ),
      title: podium.tournamentName,
      label: publicProfilePlaceLabel(podium.place),
      labelColor: tone.ink,
      detail: ['${podium.year}', if (category.isNotEmpty) category].join(' · '),
      onTap: () => _openTournament(context),
    );
  }
}

class _AwardRow extends StatelessWidget {
  const _AwardRow({required this.award});

  final VotingAward award;

  void _openResult(BuildContext context) {
    if (award.tournamentId.isEmpty || award.categoryId.isEmpty) return;
    context.pushNamed(
      AppRouteNames.tournamentVoting,
      pathParameters: {
        'tournamentId': award.tournamentId,
        'categoryId': award.categoryId,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tone = PublicProfilePalette.of(context).award;
    return _ResultRow(
      disc: PublicProfileDisc(
        color: tone.fill,
        child: const Icon(
          Icons.star_rounded,
          size: 26,
          color: PublicProfilePalette.onFill,
        ),
      ),
      title: votingAwardTitle(award),
      label: award.sharedPrize ? 'Prêmio dividido' : 'Destaque',
      spokenLabel: votingAwardFootnote(award),
      labelColor: tone.ink,
      detail: votingAwardSubtitle(award),
      onTap: () => _openResult(context),
    );
  }
}

/// Medalha, título e "Colocação · detalhe", com a colocação na cor do metal.
class _ResultRow extends StatelessWidget {
  const _ResultRow({
    required this.disc,
    required this.title,
    required this.label,
    required this.labelColor,
    required this.detail,
    required this.onTap,
    this.spokenLabel,
  });

  final Widget disc;
  final String title;
  final String label;

  /// O que o leitor de tela diz no lugar de [label].
  final String? spokenLabel;
  final Color labelColor;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = PublicProfilePalette.of(context);
    return PublicProfileRow(
      leading: disc,
      minHeight: 66,
      semanticLabel: [
        title,
        spokenLabel ?? label,
        if (detail.isNotEmpty) detail,
      ].join('. '),
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
              height: 19 / 15,
              color: palette.ink,
            ),
          ),
          const SizedBox(height: 2),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: label, style: TextStyle(color: labelColor)),
                if (detail.isNotEmpty) TextSpan(text: ' · $detail'),
              ],
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              height: 17 / 12.5,
              color: palette.muted,
            ),
          ),
        ],
      ),
    );
  }
}
