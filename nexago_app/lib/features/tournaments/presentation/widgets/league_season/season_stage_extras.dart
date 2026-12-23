import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/league_season/league_season_view.dart';
import '../tournament_poster/poster_atoms.dart';
import 'season_fit.dart';
import 'season_page_frame.dart';
import 'season_style.dart';

/// A frase que liga a etapa ao ranking de quem olha, sob um fio.
class SeasonStandingNote extends StatelessWidget {
  const SeasonStandingNote({
    super.key,
    required this.note,
    required this.fit,
    this.textKey,
  });

  final LeagueStageStandingNote note;

  /// Chave do texto, para quem mede as linhas dele.
  final Key? textKey;
  final SeasonFit fit;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SeasonRule(),
      SizedBox(height: fit.isRoomy ? 16 : 12),
      Text.rich(
        key: textKey,
        TextSpan(
          style: SeasonStyle.text(
            13,
            20,
            weight: FontWeight.w400,
            color: posterSecondary(context),
          ),
          children: [
            TextSpan(
              text: note.strong,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: context.themeColors.onSurface,
              ),
            ),
            if (note.text.isNotEmpty) TextSpan(text: ' ${note.text}'),
          ],
        ),
      ),
    ],
  );
}

/// "Outros torneios desta etapa": uma linha tocável por torneio.
class SeasonOtherTournaments extends StatelessWidget {
  const SeasonOtherTournaments({
    super.key,
    required this.tournaments,
    required this.onOpen,
    this.hasRule = true,
  });

  final List<LeagueStageTournamentLink> tournaments;
  final ValueChanged<String> onOpen;

  /// O fio de cima; some logo abaixo de uma capa que já termina em corte.
  final bool hasRule;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (hasRule) ...[const SeasonRule(), const SizedBox(height: 16)],
      Semantics(
        header: true,
        child: Text(
          'Outros torneios desta etapa',
          style: SeasonStyle.text(
            14,
            20,
            weight: FontWeight.w700,
            color: context.themeColors.onSurface,
          ),
        ),
      ),
      for (final tournament in tournaments) _row(context, tournament),
    ],
  );

  Widget _row(BuildContext context, LeagueStageTournamentLink tournament) {
    final detail = tournament.detail;
    return PosterPressable(
      onTap: () => onOpen(tournament.tournamentId),
      semanticLabel:
          '${[tournament.name, if (detail != null) detail].join('. ')}. '
          'Abrir torneio',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tournament.name,
                    style: SeasonStyle.text(
                      13,
                      20,
                      weight: FontWeight.w600,
                      color: context.themeColors.onSurface,
                    ),
                  ),
                  if (detail != null)
                    Text(
                      detail,
                      style: SeasonStyle.text(
                        12,
                        16,
                        color: posterSecondary(context),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: posterSecondary(context),
            ),
          ],
        ),
      ),
    );
  }
}
