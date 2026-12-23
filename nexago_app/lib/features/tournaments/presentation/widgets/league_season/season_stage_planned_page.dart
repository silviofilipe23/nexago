import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../domain/discovery_spotlight_models.dart';
import '../../../domain/league_season/league_season_view.dart';
import '../tournament_poster/poster_atoms.dart';
import 'season_fit.dart';
import 'season_page_frame.dart';
import 'season_stage_cover.dart';
import 'season_stage_extras.dart';
import 'season_style.dart';

/// Etapa prevista, ainda sem torneio: nada para tocar.
class SeasonStagePlannedPage extends StatelessWidget {
  const SeasonStagePlannedPage({
    super.key,
    required this.page,
    required this.sport,
  });

  final LeagueStagePlannedPage page;

  /// Para a arte do esporte atrás do título.
  final String sport;

  @override
  Widget build(BuildContext context) => SeasonFitBuilder(builder: _page);

  Widget _page(BuildContext context, SeasonFit fit) {
    final standing = page.standing;
    return SeasonPageFrame(
      fit: fit,
      tail: standing == null
          ? null
          : (textKey) => SeasonInset(
              top: fit.blockGap,
              child: SeasonStandingNote(
                note: standing,
                fit: fit,
                textKey: textKey,
              ),
            ),
      children: [
        Expanded(child: _cover(fit)),
        SeasonInset(
          top: SeasonStageCover.gapBelow(context, fit),
          child: Text(
            page.message,
            style: SeasonStyle.text(
              14,
              22,
              weight: FontWeight.w400,
              color: posterSecondary(context),
            ),
          ),
        ),
      ],
    );
  }

  Widget _cover(SeasonFit fit) => SeasonStageCover(
    fit: fit,
    sport: sport,
    topVeil: 0.36,
    middleVeil: 0.16,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SeasonStageHeader(
          stageLabel: page.stageLabel,
          statusLabel: page.statusLabel,
          statusTone: SpotlightTone.muted,
        ),
        const SizedBox(height: 16),
        const Spacer(),
        _title(),
      ],
    ),
  );

  Widget _title() {
    final date = page.dateLine;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          page.title,
          style: SeasonStyle.text(
            32,
            36,
            weight: FontWeight.w800,
            color: AppColors.white,
            spacing: -1.2,
          ),
        ),
        if (date != null) ...[
          const SizedBox(height: 4),
          Text(
            date,
            style: SeasonStyle.text(
              14,
              20,
              weight: FontWeight.w600,
              color: SeasonStyle.photoSecondary,
            ),
          ),
        ],
      ],
    );
  }
}
