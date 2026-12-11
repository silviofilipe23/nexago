import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/nexa_bottom_nav_bar.dart';
import '../../../core/layout/nexa_page_header.dart';
import '../../../core/router/navigation_helpers.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/ui/nexa_card.dart';
import '../../../core/ui/nexa_skeleton.dart';
import '../../ranking/domain/ranking_providers.dart';
import '../../tournaments/presentation/widgets/compete_hub/compete_hub_ranking_row.dart';
import '../domain/athlete_shell_providers.dart';
import 'widgets/community/community_feed_section.dart';
import 'widgets/athlete_home/athlete_account_sheet.dart';
import '../../../core/layout/nexa_content_width.dart';

/// Comunidade no padrão do painel do portal web: feed automático primeiro
/// (aberturas de inscrição e campeões), "Ranking em destaque" como card
/// depois — a posição do atleta vive destacada dentro do próprio card.
///
/// É a última aba do shell enquanto a Loja está desligada; com a Loja na barra,
/// abre como página própria ([standalone], rota `/comunidade`) pelo "Ver todos"
/// da Home — com "voltar", sem a barra inferior e com rolagem própria (o
/// controller da aba passa a ser da Loja).
class AthleteCommunityPage extends ConsumerWidget {
  const AthleteCommunityPage({super.key, this.standalone = false});

  final bool standalone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.themeColors;
    final bottomClearance = (standalone ? 0 : nexaBottomNavBarHeight(context)) +
        MediaQuery.viewPaddingOf(context).bottom +
        16;
    final title = Text(
      'Comunidade',
      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
            color: colors.onSurface,
          ),
    );

    final page = NexaPageHeader(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (standalone)
            Row(
              children: [
                Material(
                  color: colors.surfaceRaised,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    onTap: () => popOrGo(context, AppRoutes.discover),
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 40,
                      height: 40,
                      child: Icon(
                        Icons.chevron_left_rounded,
                        color: colors.onSurface,
                        semanticLabel: 'Voltar',
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: title),
              ],
            )
          else
            // Como aba, no lugar do voltar entra a conta — o mesmo canto das
            // outras abas.
            Row(
              children: [
                const AthleteAccountButton(origin: 'comunidade'),
                const SizedBox(width: 10),
                Expanded(child: title),
              ],
            ),
          const SizedBox(height: 3),
          Text(
            'O QUE ESTÁ ROLANDO NOS ESPORTES DE AREIA',
            style: AppTypography.eyebrow.copyWith(
              color: context.themeColors.onSurfaceMuted,
            ),
          ),
        ],
      ),
      child: CustomScrollView(
        // Página própria: o controller primário da rota (o 5º do shell é da
        // Loja nesse caso).
        controller: standalone
            ? null
            : ref
                .watch(athleteShellScrollRegistryProvider)
                .controllerFor(athleteShellCommunityTabIndex),
        slivers: [
          for (final sliver in [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.screenH,
                AppSpacing.sm,
                AppSpacing.screenH,
                bottomClearance,
              ),
              sliver: SliverList.list(
                children: const [
                  CommunityFeedSection(),
                  SizedBox(height: AppSpacing.sectionGap),
                  _CommunityRankingCard(),
                ],
              ),
            ),
          ])
            SliverNexaContentWidth(sliver: sliver)
        ],
      ),
    );
    if (!standalone) return page;
    return Scaffold(backgroundColor: colors.canvas, body: page);
  }
}

/// Card "Ranking em destaque" (paridade com o portal): kicker de temporada,
/// top 10 com a linha do atleta destacada — e apensada quando fora do top.
class _CommunityRankingCard extends ConsumerWidget {
  const _CommunityRankingCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entriesAsync = ref.watch(communityRankingEntriesProvider);
    final snapshotAsync = ref.watch(hubAthleteRankingSnapshotProvider);
    final colors = context.themeColors;

    final kicker = snapshotAsync.valueOrNull?.isSeasonMode == true
        ? 'TEMPORADA ${snapshotAsync.valueOrNull?.seasonYear}'
        : 'RANKING GERAL';

    return NexaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      kicker,
                      style: AppTypography.eyebrow
                          .copyWith(color: colors.onSurfaceMuted),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Ranking em destaque',
                      style: AppTypography.titleM
                          .copyWith(color: colors.onSurface),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () =>
                    context.pushNamed(AppRouteNames.athleteRanking),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.brand,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text('Ver ranking'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          entriesAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Column(
                children: [
                  NexaSkeleton(height: 44, radius: AppRadii.smAll),
                  SizedBox(height: AppSpacing.sm),
                  NexaSkeleton(height: 44, radius: AppRadii.smAll),
                  SizedBox(height: AppSpacing.sm),
                  NexaSkeleton(height: 44, radius: AppRadii.smAll),
                ],
              ),
            ),
            error: (_, _) => Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Text(
                'Não foi possível carregar o ranking.',
                style:
                    AppTypography.bodyS.copyWith(color: colors.onSurfaceMuted),
              ),
            ),
            data: (entries) {
              if (entries.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  child: Text(
                    'Ranking ainda sem pontuações — ele aparece aqui após os '
                    'primeiros resultados oficiais.',
                    style: AppTypography.bodyS
                        .copyWith(color: colors.onSurfaceMuted),
                  ),
                );
              }
              return Column(
                children: [
                  for (final entry in entries)
                    CompeteHubRankingRow(entry: entry),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
