import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/league_season/league_season_view.dart';
import '../discovery_spotlight/spotlight_tone.dart';
import '../tournament_poster/poster_atoms.dart';
import 'season_rank_header.dart';
import 'season_rank_text.dart';

/// O conteúdo da faixa recolhida: alça, colocação, categoria e o estado de
/// quem olha.
class SeasonRankStrip extends StatelessWidget {
  const SeasonRankStrip({super.key, required this.strip});

  static const double _contentHeight = 56;

  final LeagueSeasonStrip strip;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Column(
        children: [
          const SeasonRankHandle(),
          const SizedBox(height: 4),
          SizedBox(
            height: _contentHeight,
            child: Row(
              children: [
                if (strip.rankLabel.isNotEmpty) ...[
                  // Com a letra do sistema grande o número encolhe em vez de
                  // cortar na altura fixa da faixa.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      strip.rankLabel,
                      maxLines: 1,
                      style: seasonRankText(
                        36,
                        40,
                        FontWeight.w800,
                        colors.onSurface,
                        letterSpacing: -2,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(child: _StripLines(strip: strip)),
                const SizedBox(width: 12),
                Icon(
                  Icons.keyboard_arrow_up_rounded,
                  size: 24,
                  color: posterSecondary(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// As duas linhas de texto. A faixa tem altura fixa: em vez de cortar, o texto
/// encolhe quando a letra do aparelho é grande.
class _StripLines extends StatelessWidget {
  const _StripLines({required this.strip});

  final LeagueSeasonStrip strip;

  @override
  Widget build(BuildContext context) {
    final status = strip.status;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            strip.eyebrow,
            maxLines: 1,
            style: seasonRankText(
              12,
              16,
              FontWeight.w500,
              posterSecondary(context),
            ),
          ),
          const SizedBox(height: 2),
          Text.rich(
            TextSpan(
              text: strip.title,
              children: [
                if (status != null)
                  TextSpan(
                    text: ' · $status',
                    style: TextStyle(
                      color: spotlightToneColor(context, strip.statusTone),
                    ),
                  ),
              ],
            ),
            maxLines: 1,
            style: seasonRankText(
              14,
              20,
              FontWeight.w700,
              context.themeColors.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
