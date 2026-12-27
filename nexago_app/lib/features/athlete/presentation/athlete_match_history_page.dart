import 'package:flutter/material.dart';
import 'package:nexago_app/core/layout/nexa_app_bar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/ui/app_snackbar.dart';
import '../../arenas/domain/booking_result_record_providers.dart';
import '../../arenas/domain/pelada.dart';
import '../../arenas/presentation/arena_booking_navigation.dart';
import '../../arenas/presentation/pelada_analytics.dart';
import '../../arenas/presentation/peladas_list.dart';
import '../domain/match_history/athlete_match_history_models.dart';
import '../domain/match_history/athlete_match_history_providers.dart';
import 'widgets/match_history/match_history_filter_chips.dart';
import 'widgets/match_history/match_history_match_card.dart';
import 'widgets/match_history/match_history_month_header.dart';
import 'widgets/match_history/match_history_season_card.dart';
import 'widgets/match_history/match_history_tab_switcher.dart';
import 'widgets/match_history/match_history_tournament_card.dart';
import 'widgets/match_history/match_history_tournament_stats_row.dart';
import 'package:nexago_app/core/ui/nexa_skeleton.dart';
import '../../../core/layout/nexa_content_width.dart';

/// Histórico de partidas e torneios do atleta (protótipos 07/08).
class AthleteMatchHistoryPage extends ConsumerWidget {
  const AthleteMatchHistoryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bundleAsync = ref.watch(currentAthleteMatchHistoryBundleProvider);
    final theme = Theme.of(context);
    final colors = context.themeColors;

    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: _appBar(context, theme, colors),
      body: bundleAsync.when(
        loading: () => const NexaListSkeleton.cards(cardHeight: 96),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Não foi possível carregar o histórico.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: colors.onSurfaceMuted,
              ),
            ),
          ),
        ),
        data: (bundle) => _ReadyBody(bundle: bundle),
      ),
    );
  }

  PreferredSizeWidget _appBar(
    BuildContext context,
    ThemeData theme,
    AppThemeColors colors,
  ) {
    return NexaAppBar(
      backgroundColor: colors.canvas,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      leading: Padding(
        padding: const EdgeInsets.only(left: 12),
        child: Center(
          child: Material(
            color: colors.surfaceRaised,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              onTap: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go(AppRoutes.athleteSettings);
                }
              },
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 40,
                height: 40,
                child: Icon(
                  Icons.chevron_left_rounded,
                  color: colors.onSurface,
                ),
              ),
            ),
          ),
        ),
      ),
      title: Text(
        'Histórico',
        style: theme.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w800,
          color: colors.onSurface,
          letterSpacing: -0.3,
        ),
      ),
    );
  }
}

class _ReadyBody extends ConsumerWidget {
  const _ReadyBody({required this.bundle});

  final AthleteMatchHistoryBundle bundle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(matchHistoryTabProvider);
    final filter = ref.watch(matchHistoryFilterProvider);
    final derived = MatchHistoryDerived(
      bundle: bundle,
      tab: tab,
      filter: filter,
    );
    // O número da aba: peladas confirmadas no ano (o mesmo do resumo).
    final peladas = ref.watch(myBookingResultsProvider).valueOrNull;
    final peladaCount = peladas == null
        ? null
        : peladasSummary(
            peladasOf(peladas, ref.watch(bookingResultUidProvider)),
            ref.watch(bookingResultUidProvider),
            year: DateTime.now().year,
          ).sessions;

    // As Peladas vão de borda a borda (o vidro do filtro delas também) e
    // cuidam das próprias margens; o resto fica nas margens da lista.
    const side = 20.0;
    const bottom = 32.0;
    final isPeladas = tab == MatchHistoryTab.peladas;

    return NexaReadableInset(
        builder: (_, inset) => ListView(
              padding: EdgeInsets.fromLTRB(
                isPeladas ? 0 : side + inset,
                8,
                isPeladas ? 0 : side + inset,
                bottom,
              ),
              children: [
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: isPeladas ? side + inset : 0,
                  ),
                  child: MatchHistoryTabSwitcher(
                    tab: tab,
                    matchCount: derived.matchCount,
                    tournamentCount: derived.tournamentCount,
                    peladaCount: peladaCount,
                    onTabChanged: (t) {
                      ref.read(matchHistoryTabProvider.notifier).state = t;
                      if (t == MatchHistoryTab.peladas) {
                        logPelada(ref, (a) => a.logPeladasTabViewed());
                      }
                    },
                  ),
                ),
                SizedBox(height: 16),
                if (isPeladas)
                  MyPeladasTab(
                    inset: inset,
                    trailing: bottom,
                    onReserve: () => openDiscoverReservarTab(context, ref: ref),
                  )
                else if (tab == MatchHistoryTab.matches) ...[
                  MatchHistorySeasonCard(summary: bundle.seasonSummary),
                  SizedBox(height: 16),
                  MatchHistoryFilterChips(
                    filter: filter,
                    onFilterChanged: (f) =>
                        ref.read(matchHistoryFilterProvider.notifier).state = f,
                  ),
                  SizedBox(height: 16),
                  if (derived.monthGroups.isEmpty)
                    _emptyState(context, 'Nenhuma partida neste filtro.')
                  else
                    ...derived.monthGroups.expand((group) {
                      return [
                        MatchHistoryMonthHeader(
                          title: group.title,
                          summaryLabel: group.summaryLabel,
                        ),
                        ...group.matches.map(
                          (m) => MatchHistoryMatchCard(
                            match: m,
                            onTap: () => _openMatchDetail(context, m.id),
                          ),
                        ),
                      ];
                    }),
                ] else ...[
                  MatchHistoryTournamentStatsRow(counts: derived.medalCounts),
                  SizedBox(height: 16),
                  ...bundle.tournaments.map(
                    (t) => MatchHistoryTournamentCard(
                      tournament: t,
                      onTap: () => _onTournamentTap(context, t),
                    ),
                  ),
                ],
              ],
            ));
  }

  void _openMatchDetail(BuildContext context, String matchId) {
    context.pushNamed(
      AppRouteNames.athleteMatchDetail,
      pathParameters: {'matchId': matchId},
    );
  }

  void _onTournamentTap(BuildContext context, AthleteTournamentHistoryItem t) {
    final id = (t.tournamentId ?? t.id).trim();
    if (id.isEmpty) {
      showAppSnackBar(context, 'Torneio indisponível.');
      return;
    }
    context.push(
      AppRoutes.athleteTournamentDetail.replaceFirst(
        ':tournamentId',
        Uri.encodeComponent(id),
      ),
    );
  }

  Widget _emptyState(BuildContext context, String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Center(
        child: Text(
          message,
          style: TextStyle(color: context.themeColors.onSurfaceMuted),
        ),
      ),
    );
  }
}
