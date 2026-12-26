import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/tournament_match.dart';
import '../../../domain/tournament_match_card_row.dart';
import '../../../domain/tournament_match_display.dart';
import '../tournament_match_live_badge.dart';
import 'trail_labels.dart';
import 'trail_shared.dart';

/// "De olho": a partida de onde sai o próximo adversário. Mora dentro do passo
/// que ela decide, para a relação entre as duas não precisar de explicação.
class TrailWatchCard extends StatelessWidget {
  const TrailWatchCard({
    super.key,
    required this.data,
    required this.feeder,
    required this.onOpenMatch,
  });

  final TrailData data;
  final TournamentMatch feeder;
  final ValueChanged<String> onOpenMatch;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final row = data.rowOf(feeder);
    final live = row.state == TournamentMatchRowState.live;
    final status = live
        ? 'Ao vivo'
        : feeder.scheduleTime == null
            ? 'Sem horário'
            : row.stateLabel;
    // Em melhor de 3, só os pontos do set atual enganam: a linha diz também
    // quantos sets cada um tem.
    final setsLine = live && matchScoringProfile(feeder).bestOf > 1
        ? matchLiveScoreLine(feeder)
        : null;

    return TrailPressable(
      onTap: () => onOpenMatch(feeder.id),
      semanticLabel: [
        'De olho',
        if (feeder.matchNumber > 0) 'jogo ${feeder.matchNumber}',
        status,
        if (live)
          '${row.sideA.name} ${row.sideA.score}, '
              '${row.sideB.name} ${row.sideB.score}'
        else
          '${row.sideA.name} contra ${row.sideB.name}',
        if (matchCourtLabelForCard(feeder).isNotEmpty)
          matchCourtLabelForCard(feeder),
      ].join(', '),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: colors.surfaceRaised,
          borderRadius: AppRadii.lgAll,
          border: Border.all(
            color: live
                ? colors.live.withValues(alpha: 0.45)
                : colors.onSurfaceMuted.withValues(alpha: 0.14),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TrailEyebrow(
              left: 'De olho · $status',
              leftColor: colors.onSurface,
              leading: live
                  ? const TournamentMatchCardLiveDot(size: 8)
                  : Icon(
                      Icons.visibility_outlined,
                      size: 15,
                      color: colors.trailSoft,
                    ),
              right: matchMetaLabelForCard(feeder),
            ),
            const SizedBox(height: 10),
            _Side(side: row.sideA, live: live),
            const SizedBox(height: 8),
            _Side(side: row.sideB, live: live),
            if (setsLine != null) ...[
              const SizedBox(height: 8),
              Text(
                setsLine.replaceAll('-', '–'),
                style: AppTypography.monoMeta.copyWith(color: colors.trailSoft),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Side extends StatelessWidget {
  const _Side({required this.side, required this.live});

  final TournamentMatchRowSide side;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final strong = !live || side.leading;
    final ink = strong && !side.tbd ? colors.onSurface : colors.trailSoft;
    return Row(
      children: [
        TrailAvatars(
          side: side.tbd
              ? TrailSide.undefined(trailSlotLabel(side.name))
              : TrailSide(name: side.name, players: side.players),
          size: 26,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            side.tbd ? trailSlotLabel(side.name) : side.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 15,
              fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
              height: 1.25,
              color: ink,
            ),
          ),
        ),
        if (live) ...[
          const SizedBox(width: 10),
          Text(
            side.score,
            style: AppTypography.mono(
              fontSize: 26,
              fontWeight: strong ? FontWeight.w800 : FontWeight.w700,
              height: 30 / 26,
              color: ink,
            ),
          ),
        ],
      ],
    );
  }
}
