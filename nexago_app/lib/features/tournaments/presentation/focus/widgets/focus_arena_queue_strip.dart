import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/focus/focus_arena_logic.dart';
import '../../../domain/tournament_match.dart';
import '../../../domain/tournament_match_display.dart';
import '../focus_palette.dart';
import 'focus_arena_parts.dart';

/// Uma partida da fila "A seguir": hora, confronto, onde e o sino.
class FocusArenaQueueStrip extends StatelessWidget {
  const FocusArenaQueueStrip({
    super.key,
    required this.match,
    required this.text,
    required this.onTap,
    this.isMine = false,
    this.highlighted = false,
  });

  final TournamentMatch match;
  final FocusArenaQueueText text;
  final VoidCallback onTap;
  final bool isMine;

  /// Fita laranja: só a PRÓXIMA partida do atleta. As outras dele levam a hora
  /// em laranja, porque duas fitas chapadas disputariam o mesmo olhar.
  final bool highlighted;

  /// Abaixo disto o "Seguir" escrito espremeria o confronto; fica só o sino.
  static const double _labeledMinWidth = 340;

  @override
  Widget build(BuildContext context) {
    final time = matchTimeLabelForCard(match);
    final foreground = highlighted ? AppColors.canvas : AppColors.onSurface;
    final scaler = MediaQuery.textScalerOf(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final labeled =
            highlighted &&
            constraints.maxWidth >= scaler.scale(_labeledMinWidth);
        final timeView = ExcludeSemantics(
          child: _Time(
            time: time,
            big: highlighted,
            color: isMine && !highlighted ? AppColors.brand : foreground,
          ),
        );
        final matchup = ExcludeSemantics(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                text.title,
                // Quatro nomes compridos em 320 px: a fita cresce,
                // porque cortar esconderia justamente o adversário.
                maxLines: 6,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.soraRegular(
                  fontSize: highlighted ? 15 : 13,
                  height: 1.3,
                  color: foreground,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                text.meta,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.soraRegular(
                  fontSize: 12,
                  height: 1.3,
                  fontWeight: highlighted ? FontWeight.w600 : FontWeight.w400,
                  color: highlighted
                      ? AppColors.canvas
                      : AppColors.onSurfaceMuted,
                ),
              ),
            ],
          ),
        );
        final bell = FocusArenaBell(
          match: match,
          labeled: labeled,
          compactWhenFollowing: highlighted,
          spokenMatch: text.meta,
          color: highlighted ? AppColors.canvas : FocusPalette.deckNear,
        );
        return FocusArenaSurface(
          semanticLabel: [
            // Na rodada King of the Court o título já é "Sua rodada".
            if (isMine && !match.isKingOfCourt) 'Sua partida',
            time.isEmpty ? 'Horário a definir' : time,
            text.title
                .replaceAll('\u00A0', ' ')
                .replaceFirst(' × ', ' contra '),
            text.meta.replaceAll(' · ', ', '),
            'Ver partida',
          ].join('. '),
          color: highlighted ? AppColors.brand : AppColors.surfaceRaised,
          radius: AppRadii.lgAll,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: highlighted ? 76 : 64),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                // A fita laranja é mais larga que as outras: o recuo extra
                // mantém as horas na mesma coluna.
                highlighted ? 24 : AppSpacing.lg,
                AppSpacing.sm,
                10,
                AppSpacing.sm,
              ),
              child: focusArenaStacksText(context)
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(child: timeView),
                            bell,
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        matchup,
                      ],
                    )
                  : Row(
                      children: [
                        timeView,
                        const SizedBox(width: 14),
                        Expanded(child: matchup),
                        bell,
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }
}

class _Time extends StatelessWidget {
  const _Time({required this.time, required this.big, required this.color});

  final String time;
  final bool big;
  final Color color;

  @override
  Widget build(BuildContext context) {
    // Largura fixa: as horas formam uma coluna, e "A definir" quebra em duas
    // linhas dentro dela em vez de empurrar o confronto.
    return SizedBox(
      width: MediaQuery.textScalerOf(context).scale(big ? 64 : 46),
      child: time.isEmpty
          ? Text(
              'A\ndefinir',
              style: AppTypography.soraRegular(
                fontSize: 12,
                height: 1.25,
                fontWeight: FontWeight.w600,
                color: big ? color : AppColors.onSurfaceMuted,
              ),
            )
          : FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                time,
                maxLines: 1,
                style: AppTypography.mono(
                  fontSize: big ? 22 : 16,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  color: color,
                ),
              ),
            ),
    );
  }
}
