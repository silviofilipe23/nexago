import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/ui/nexa_skeleton.dart';
import '../../../domain/athlete_public_profile_models.dart';
import '../../../domain/athlete_public_profile_providers.dart';
import '../../../domain/public_profile_game_summary.dart';
import 'public_profile_number.dart';
import 'public_profile_palette.dart';
import 'public_profile_section_parts.dart';

/// A temporada em números: aproveitamento e forma recente nos torneios, e o
/// trio ranking · pontos · torneios.
class PublicProfileSeasonSection extends ConsumerWidget {
  const PublicProfileSeasonSection({
    super.key,
    required this.userId,
    required this.ranking,
  });

  final String userId;
  final AthletePublicRankingSnapshot ranking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final year = ranking.seasonYear ?? DateTime.now().year;
    final history = ref.watch(athletePublicMatchHistoryProvider(userId));
    final games = summarizePublicProfileSeason(history.valueOrNull, year);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PublicProfileSectionTitle('Temporada $year'),
        // Sem jogo na temporada, ou sem histórico, fica só o trio.
        if (games.winRatePercent case final rate?)
          _Games(games: games, rate: rate)
        else if (history.isLoading)
          const _GamesSkeleton(),
        const SizedBox(height: 18),
        _RankingTrio(ranking: ranking),
      ],
    );
  }
}

class _Games extends StatelessWidget {
  const _Games({required this.games, required this.rate});

  final PublicProfileGameSummary games;
  final int rate;

  static String _plural(int n, String one, String many) =>
      '$n ${n == 1 ? one : many}';

  @override
  Widget build(BuildContext context) {
    final palette = PublicProfilePalette.of(context);
    final form = games.recentForm;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        6,
        AppSpacing.screenH,
        0,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: _FitLeft(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PublicProfilePercent(
                    rate,
                    semanticsLabel: '$rate% de aproveitamento',
                    style: AppTypography.mono(
                      fontSize: 72,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -5,
                      height: 74 / 72,
                      color: palette.ink,
                    ),
                    signStyle: TextStyle(
                      fontSize: 40,
                      letterSpacing: 0,
                      color: palette.muted,
                    ),
                  ),
                  const SizedBox(height: 11),
                  PublicProfileSupportText(
                    '${_plural(games.wins, 'vitória', 'vitórias')} em '
                    '${_plural(games.matches, 'jogo', 'jogos')}',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _RecentForm(form: form),
              const SizedBox(height: 10),
              PublicProfileSupportText(
                form.length == 1
                    ? 'Última partida'
                    : 'Últimas ${form.length} partidas',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FitLeft extends StatelessWidget {
  const _FitLeft({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.bottomLeft,
        child: child,
      );
}

/// Da partida mais recente, maior, para trás.
class _RecentForm extends StatelessWidget {
  const _RecentForm({required this.form});

  final List<bool> form;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Forma recente, da última partida para trás: '
            '${form.map((won) => won ? 'vitória' : 'derrota').join(', ')}',
        excludeSemantics: true,
        child: Row(
          children: [
            for (final (i, won) in form.indexed)
              Container(
                width: i == 0 ? 36 : 26,
                height: i == 0 ? 36 : 26,
                margin: EdgeInsets.only(left: i == 0 ? 0 : 5),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: won
                      ? PublicProfilePalette.winFill
                      : PublicProfilePalette.lossFill,
                ),
                child: Text(
                  won ? 'V' : 'D',
                  textScaler: TextScaler.noScaling,
                  style: AppTypography.soraRegular(
                    fontSize: i == 0 ? 16 : 12,
                    fontWeight: FontWeight.w800,
                    height: 1,
                    color: PublicProfilePalette.onFill,
                  ),
                ),
              ),
          ],
        ),
      );
}

/// Segura a altura de [_Games] enquanto o histórico não chega.
class _GamesSkeleton extends StatelessWidget {
  const _GamesSkeleton();

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Carregando',
        child: TickerMode(
          enabled: !MediaQuery.disableAnimationsOf(context),
          child: const Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.screenH,
              6,
              AppSpacing.screenH,
              0,
            ),
            child: SizedBox(
              height: 103,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  NexaSkeleton(width: 132, height: 89),
                  NexaSkeleton(width: 148, height: 36),
                ],
              ),
            ),
          ),
        ),
      );
}

class _RankingTrio extends StatelessWidget {
  const _RankingTrio({required this.ranking});

  final AthletePublicRankingSnapshot ranking;

  @override
  Widget build(BuildContext context) {
    final palette = PublicProfilePalette.of(context);
    final divider = SizedBox(
      width: 1,
      height: 46,
      child: ColoredBox(color: palette.divider),
    );
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: kPublicProfileCardMargin),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      decoration: BoxDecoration(
        color: palette.tile,
        borderRadius: BorderRadius.circular(kPublicProfileCardRadius),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: _Stat(
              value: ranking.hasRank ? '#${ranking.rank}' : '—',
              label: 'Ranking',
            ),
          ),
          divider,
          Expanded(
            flex: 5,
            child: _Stat(
              value: NumberFormat.decimalPattern('pt_BR').format(ranking.points),
              label: 'Pontos',
            ),
          ),
          divider,
          Expanded(
            flex: 4,
            child: _Stat(value: '${ranking.tournamentsCount}', label: 'Torneios'),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = PublicProfilePalette.of(context);
    return MergeSemantics(
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: PublicProfileNumber(
              value,
              style: AppTypography.mono(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.2,
                height: 28 / 24,
                color: palette.ink,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: AppTypography.soraRegular(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              height: 16 / 12,
              color: palette.tileMuted,
            ),
          ),
        ],
      ),
    );
  }
}
