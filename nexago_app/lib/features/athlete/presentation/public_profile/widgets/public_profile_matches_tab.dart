import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/athlete_public_profile_providers.dart';
import '../../../domain/match_history/athlete_match_history_logic.dart';
import '../../../domain/match_history/athlete_match_history_models.dart';
import '../../../domain/match_history/public_profile_match_score.dart';
import 'public_profile_match_card.dart';
import 'public_profile_palette.dart';
import 'public_profile_section_parts.dart';
import 'public_profile_sticky_header.dart';

/// Aba Partidas: os jogos de torneio por mês e, no mês, por torneio.
class PublicProfileMatchesTab extends ConsumerWidget {
  const PublicProfileMatchesTab({
    super.key,
    required this.userId,
    required this.athleteName,
    this.onMatchTap,
  });

  final String userId;
  final String athleteName;

  /// Só o dono abre a partida.
  final ValueChanged<String>? onMatchTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(athletePublicMatchHistoryProvider(userId)).when(
            loading: () => const PublicProfileLoading(),
            error: (_, _) => const PublicProfileMessage(
              'Não foi possível carregar as partidas.',
            ),
            data: (bundle) {
              if (bundle.matches.isEmpty) {
                return const PublicProfileMessage(
                  'Nenhuma partida de torneio registrada.',
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 4),
                  for (final month in groupMatchesByMonth(bundle.matches))
                    _Month(
                      month: month,
                      athleteName: athleteName,
                      onMatchTap: onMatchTap,
                    ),
                ],
              );
            },
          );
}

class _Month extends StatelessWidget {
  const _Month({
    required this.month,
    required this.athleteName,
    required this.onMatchTap,
  });

  final MatchHistoryMonthGroup month;
  final String athleteName;
  final ValueChanged<String>? onMatchTap;

  @override
  Widget build(BuildContext context) => PublicProfileStickyHeader(
        headerHeight: MediaQuery.textScalerOf(context).scale(48),
        header: _MonthHeader(month: month),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final group in groupMatchesByCompetition(month.matches))
                PublicProfileMatchCard(
                  group: group,
                  athleteName: athleteName,
                  onMatchTap: onMatchTap,
                ),
            ],
          ),
        ),
      );
}

class _MonthHeader extends StatelessWidget {
  const _MonthHeader({required this.month});

  final MatchHistoryMonthGroup month;

  @override
  Widget build(BuildContext context) {
    final palette = PublicProfilePalette.of(context);
    final wins = month.matches.where((m) => m.isWin).length;
    final losses = month.matches.length - wins;
    final style = AppTypography.mono(
      fontSize: 15,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.4,
      color: palette.muted,
    );
    return ColoredBox(
      color: palette.sheet,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenH,
          4,
          AppSpacing.screenH,
          0,
        ),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  month.title.replaceAll(' • ', ' '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PublicProfileSectionTitle.styleOf(context),
                ),
              ),
            ),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${wins}V',
                    style: wins > 0 ? TextStyle(color: palette.win) : null,
                  ),
                  const TextSpan(text: ' '),
                  TextSpan(
                    text: '${losses}D',
                    style: losses > 0 ? TextStyle(color: palette.loss) : null,
                  ),
                ],
              ),
              semanticsLabel: '$wins ${wins == 1 ? 'vitória' : 'vitórias'}, '
                  '$losses ${losses == 1 ? 'derrota' : 'derrotas'}',
              style: style,
            ),
          ],
        ),
      ),
    );
  }
}
