import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/discovery_spotlight_models.dart';
import '../../../domain/league_season/league_season_view.dart';
import '../discovery_spotlight/spotlight_tone.dart';
import '../tournament_poster/poster_atoms.dart';
import 'season_button.dart';
import 'season_final_seats.dart';
import 'season_fit.dart';
import 'season_page_frame.dart';
import 'season_stage_cover.dart';
import 'season_style.dart';

/// A Grande Final: quem está dentro hoje, o corte e onde quem olha está.
class SeasonFinalPage extends StatelessWidget {
  const SeasonFinalPage({
    super.key,
    required this.page,
    required this.sport,
    required this.onOpenRanking,
    required this.onOpenTournament,
    this.leagueCoverUrl,
  });

  /// O mínimo de capa acima do título quando a página é baixa.
  static double _minArt(SeasonFit fit) => fit.isCompact ? 32 : 96;

  final LeagueFinalPage page;
  final String sport;
  final String? leagueCoverUrl;
  final VoidCallback onOpenRanking;
  final ValueChanged<String> onOpenTournament;

  @override
  Widget build(BuildContext context) => SeasonFitBuilder(builder: _page);

  Widget _page(BuildContext context, SeasonFit fit) {
    final empty = page.emptyMessage;
    return SeasonPageFrame(
      fit: fit,
      footerGap: 8,
      footer: _footer(),
      children: [
        Expanded(child: _cover(fit)),
        SeasonInset(
          top: SeasonStageCover.gapBelow(context, fit),
          child: Semantics(
            header: true,
            child: Text(
              page.insideTitle,
              style: SeasonStyle.text(
                14,
                20,
                weight: FontWeight.w700,
                color: context.themeColors.onSurface,
              ),
            ),
          ),
        ),
        if (page.seats.isNotEmpty)
          SeasonInset(top: 4, child: SeasonFinalSeats(seats: page.seats))
        else if (empty != null)
          SeasonInset(
            top: 4,
            child: Text(
              empty,
              style: SeasonStyle.text(
                13,
                20,
                weight: FontWeight.w400,
                color: posterSecondary(context),
              ),
            ),
          ),
        if (page.cutLabel.isNotEmpty)
          SeasonInset(top: 10, child: SeasonCutLine(label: page.cutLabel)),
      ],
    );
  }

  /// Onde quem olha está e, com a final publicada, o caminho para o torneio.
  Widget? _footer() {
    final standing = page.standing;
    final hasTournament = page.tournamentId.isNotEmpty;
    if (standing == null && !hasTournament) return null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        if (standing != null)
          _StandingCard(standing: standing, onTap: onOpenRanking),
        if (hasTournament)
          SeasonButton(
            label: 'Abrir torneio',
            look: SeasonButtonLook.neutral,
            minHeight: 48,
            fontSize: 14,
            onTap: () => onOpenTournament(page.tournamentId),
          ),
      ],
    );
  }

  Widget _cover(SeasonFit fit) {
    final hasCover = leagueCoverUrl?.trim().isNotEmpty ?? false;
    return SeasonStageCover(
      fit: fit,
      sport: sport,
      coverUrl: leagueCoverUrl,
      backdrop: hasCover ? null : const _TrophyBackdrop(),
      topVeil: 0.30,
      stops: const [0, 0.30, 0.76, 1],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          SizedBox(height: _minArt(fit)),
          Semantics(
            header: true,
            child: Transform.translate(
              offset: const Offset(-2, 0),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  page.title,
                  maxLines: 1,
                  style: SeasonStyle.text(
                    40,
                    44,
                    weight: FontWeight.w800,
                    color: AppColors.white,
                    spacing: -1.8,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            page.subtitle,
            style: SeasonStyle.text(
              14,
              20,
              weight: FontWeight.w600,
              color: AppColors.white,
            ),
          ),
        ],
      ),
    );
  }
}

/// Sem capa da liga: brilho laranja e a taça, escuro nos dois temas porque o
/// título por cima é branco.
class _TrophyBackdrop extends StatelessWidget {
  const _TrophyBackdrop();

  static const double _cupSize = 112;

  /// Numa capa baixa a taça encolhe para não encostar no título.
  static const double _cupShare = 0.42;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: RadialGradient(
        center: const Alignment(0, -0.35),
        radius: 0.9,
        colors: [
          Color.alphaBlend(
            AppColors.brand.withValues(alpha: 0.48),
            AppColors.surfaceRaised,
          ),
          AppColors.surfaceRaised,
        ],
      ),
    ),
    child: LayoutBuilder(
      builder: (context, constraints) => Align(
        alignment: const Alignment(0, -0.55),
        child: Icon(
          Icons.emoji_events_outlined,
          size: math.min(_cupSize, constraints.maxHeight * _cupShare),
          color: AppColors.pending,
        ),
      ),
    ),
  );
}

/// O cartão do pé: quem olha, ou a última vaga. Abre o ranking.
class _StandingCard extends StatelessWidget {
  const _StandingCard({required this.standing, required this.onTap});

  final LeagueFinalStanding standing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final secondary = posterSecondary(context);
    final isPlain =
        standing.tone == SpotlightTone.neutral ||
        standing.tone == SpotlightTone.muted;
    return PosterPressable(
      onTap: onTap,
      semanticLabel: standing.semanticLabel,
      child: Container(
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
        decoration: BoxDecoration(
          color: colors.onSurface.withValues(alpha: SeasonStyle.fillAlpha),
          borderRadius: AppRadii.lgAll,
        ),
        child: Row(
          children: [
            Text(
              standing.rankLabel,
              style: SeasonStyle.text(
                28,
                32,
                weight: FontWeight.w800,
                color: colors.onSurface,
                spacing: -1.2,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    standing.title,
                    style: SeasonStyle.text(
                      14,
                      20,
                      weight: FontWeight.w700,
                      color: colors.onSurface,
                    ),
                  ),
                  Text(
                    standing.note,
                    style: SeasonStyle.text(
                      12,
                      16,
                      color: isPlain
                          ? secondary
                          : spotlightToneColor(context, standing.tone),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.keyboard_arrow_up_rounded, size: 24, color: secondary),
          ],
        ),
      ),
    );
  }
}
