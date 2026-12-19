import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../tournaments/domain/tournament_match_card_row.dart';
import '../../../../tournaments/domain/tournament_match_card_view_model.dart';
import '../../../domain/athlete_home_followed_match_line.dart';
import 'athlete_home_surface.dart';

/// Tamanho do card compacto de "Acompanhando".
const double kAthleteHomeFollowedCardWidth = 270;
const double kAthleteHomeFollowedCardHeight = 120;

/// O card é foto com véu escuro: cores fixas em qualquer tema.
const Color kAthleteHomeFollowedInk = Color(0xFFF5F5F7);
const Color kAthleteHomeFollowedInkSoft = Color(0xFFC9C9D0);
const Color _liveInk = Color(0xFFFF6B61);

/// Card compacto de uma partida seguida, sobre uma foto escurecida: a linha
/// de cima (ao vivo ou o horário, quadra e set), as duas duplas e, ao vivo,
/// os pontos do set.
class AthleteHomeFollowedMatchCard extends StatelessWidget {
  const AthleteHomeFollowedMatchCard({
    super.key,
    required this.viewModel,
    required this.onTap,
    this.trailing,
    this.backgroundAsset,
  });

  final TournamentMatchCardViewModel viewModel;

  /// Foto de fundo; sem ela, fundo liso escuro.
  final String? backgroundAsset;
  final VoidCallback onTap;

  /// Ação no canto de cima (o "Deixar de seguir").
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final row = buildTournamentMatchRow(viewModel: viewModel);
    final live = row.state == TournamentMatchRowState.live;
    final status = followedMatchStatusLine(viewModel.match, row.state);

    return SizedBox(
      width: kAthleteHomeFollowedCardWidth,
      height: kAthleteHomeFollowedCardHeight,
      child: Material(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(kAthleteHomeCardRadius),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            image: backgroundAsset == null
                ? null
                : DecorationImage(
                    image: AssetImage(backgroundAsset!),
                    fit: BoxFit.cover,
                    colorFilter: ColorFilter.mode(
                      Color(live ? 0xBD050505 : 0xC7050505),
                      BlendMode.srcOver,
                    ),
                  ),
          ),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 32,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            status,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.ui(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color:
                                  live ? _liveInk : kAthleteHomeFollowedInkSoft,
                            ),
                          ),
                        ),
                        if (trailing != null) trailing!,
                      ],
                    ),
                  ),
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _TeamLine(side: row.sideA, live: live, first: true),
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _TeamLine(side: row.sideB, live: live, first: false),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TeamLine extends StatelessWidget {
  const _TeamLine({
    required this.side,
    required this.live,
    required this.first,
  });

  final TournamentMatchRowSide side;
  final bool live;

  /// Sem placar, a primeira dupla vai em destaque, como no protótipo.
  final bool first;

  @override
  Widget build(BuildContext context) {
    final strong = live ? side.leading : first;
    final color =
        strong ? kAthleteHomeFollowedInk : kAthleteHomeFollowedInkSoft;
    final name = side.name.trim().isEmpty ? 'A definir' : side.name.trim();
    return Row(
      children: [
        Expanded(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.ui(
              fontSize: 15,
              fontWeight: strong ? FontWeight.w700 : FontWeight.w400,
              color: color,
            ),
          ),
        ),
        if (live) ...[
          const SizedBox(width: 8),
          Text(
            side.score,
            style: AppTypography.soraRegular(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ],
    );
  }
}
