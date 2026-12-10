import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/core/time/nexago_event_timezone.dart';

import '../../../domain/category_ops/category_ops_models.dart';
import '../../../domain/match_ops/match_ops_providers.dart';
import '../../../domain/tournament_ops/tournament_ops_providers.dart';
import '../../../../tournaments/domain/tournament_match.dart';
import '../../../../tournaments/domain/tournament_match_card_view_model.dart';
import '../../../../tournaments/domain/tournament_match_display.dart';
import '../organizer_match_court_assign.dart';
import 'organizer_match_card.dart';
import 'organizer_match_card_logic.dart';

/// Card de partida da Central no tablet ("capa de partida"): foto dos
/// jogadores de cada dupla lado a lado, VS (ou placar) no meio e rodapé com
/// quadra, horário e ações.
///
/// [courts] alimenta os atalhos "Q1", "Q2"… da partida sem quadra;
/// [onAssignCourt] grava a quadra escolhida. Sem quadras, só "Definir
/// quadra", que abre a partida como o toque no card.
class OrganizerMatchTabletCard extends ConsumerWidget {
  const OrganizerMatchTabletCard({
    super.key,
    required this.row,
    required this.onOpen,
    this.courts = const [],
    this.onAssignCourt,
    this.assigningCourt = false,
    this.enriched,
  });

  final OrganizerMatchRow row;
  final VoidCallback onOpen;
  final List<TournamentCourt> courts;
  final ValueChanged<String>? onAssignCourt;

  /// Enquanto a quadra desta partida está sendo gravada.
  final bool assigningCourt;

  /// Quando omitido, resolve via [organizerMatchCardsByIdProvider].
  final TournamentMatchCardViewModel? enriched;

  static const double coverHeight = 192;

  /// Máximo de atalhos de quadra no rodapé; o resto fica no "Definir quadra".
  static const int maxCourtShortcuts = 4;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.themeColors;
    final match = row.match;
    final cardVm = enriched ??
        ref
            .watch(organizerMatchCardsByIdProvider(match.tournamentId))
            .valueOrNull?[match.id];
    final categories = ref
            .watch(organizerTournamentDetailProvider(match.tournamentId))
            .valueOrNull
            ?.categories ??
        const [];
    final categoryLabel = MatchOpsLogic.categoryCompactLabel(
      categoryId: match.categoryId,
      categories: categories,
    );

    return Material(
      color: colors.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colors.onSurface.withValues(alpha: 0.10)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Cover(
              row: row,
              enriched: cardVm,
              categoryLabel: categoryLabel,
            ),
            _Footer(
              row: row,
              courts: courts,
              onOpen: onOpen,
              onAssignCourt: onAssignCourt,
              assigningCourt: assigningCourt,
            ),
          ],
        ),
      ),
    );
  }
}

/// Selo retangular sobre a capa ("#1", "MASC OPEN").
class _CoverTag extends StatelessWidget {
  const _CoverTag(
      {required this.label, required this.color, this.mono = false});

  final String label;
  final Color color;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final style = mono
        ? AppTypography.mono(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
            height: 14 / 11,
            color: color,
          )
        : TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
            height: 14 / 11,
            color: color,
          );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: context.themeColors.canvas.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(label, style: style),
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover({
    required this.row,
    required this.enriched,
    required this.categoryLabel,
  });

  final OrganizerMatchRow row;
  final TournamentMatchCardViewModel? enriched;
  final String categoryLabel;

  (OrganizerCategoryPlayerInfo, OrganizerCategoryPlayerInfo) _players({
    required bool sideA,
    required String teamLabel,
  }) {
    final team = sideA ? enriched?.teamA : enriched?.teamB;
    if (team == null) return organizerMatchPlayersFromLabel(teamLabel);
    return MatchOpsLogic.teamPlayersFromCardTeam(
      team: team,
      teamId: sideA ? row.match.teamAId : row.match.teamBId,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final match = row.match;
    final matchNumber = matchNumberLabelForCard(match);
    final round = matchRoundLabel(match).trim();
    final score = organizerMatchHeadlineScore(row);

    Widget half({required bool sideA}) {
      final label = organizerMatchTeamLabel(
        match: match,
        sideA: sideA,
        enrichedTeam: sideA ? enriched?.teamA : enriched?.teamB,
      );
      final players = _players(sideA: sideA, teamLabel: label);
      return _TeamHalf(
        players: players,
        name: organizerMatchTeamFirstNames(players, fallback: label),
        seed: organizerMatchTeamSeed(match, sideA: sideA),
        alignEnd: !sideA,
        highlightSeed: sideA,
        topTags: sideA
            ? [
                if (matchNumber.isNotEmpty)
                  _CoverTag(
                    label: matchNumber,
                    color: colors.brandText,
                    mono: true,
                  ),
                if (categoryLabel.trim().isNotEmpty)
                  _CoverTag(
                    label: categoryLabel.toUpperCase(),
                    color: colors.onSurface,
                  ),
              ]
            : [if (round.isNotEmpty) _RoundPill(label: round)],
      );
    }

    return SizedBox(
      height: OrganizerMatchTabletCard.coverHeight,
      child: ColoredBox(
        color: colors.canvas,
        child: Stack(
          children: [
            Positioned.fill(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: half(sideA: true)),
                  // Fio entre as duplas.
                  ColoredBox(
                    color: colors.canvas.withValues(alpha: 0.8),
                    child: const SizedBox(width: 1),
                  ),
                  Expanded(child: half(sideA: false)),
                ],
              ),
            ),
            Center(
              child: _VersusBadge(score: score),
            ),
          ],
        ),
      ),
    );
  }
}

class _TeamHalf extends StatelessWidget {
  const _TeamHalf({
    required this.players,
    required this.name,
    required this.seed,
    required this.alignEnd,
    required this.highlightSeed,
    required this.topTags,
  });

  final (OrganizerCategoryPlayerInfo, OrganizerCategoryPlayerInfo) players;
  final String name;
  final int? seed;
  final bool alignEnd;
  final bool highlightSeed;
  final List<Widget> topTags;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    // A dupla da direita encosta à direita; o VS no meio pede 32 de folga.
    const edge = 12.0;
    const towardCenter = 32.0;

    return Stack(
      fit: StackFit.expand,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _PlayerPhoto(player: players.$1)),
            Expanded(child: _PlayerPhoto(player: players.$2)),
          ],
        ),
        // Degradê: escuro em cima para os selos, cor do card embaixo para o
        // nome ler sobre qualquer foto.
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [
                colors.surfaceCard,
                colors.canvas.withValues(alpha: 0.25),
                colors.canvas.withValues(alpha: 0.5),
              ],
            ),
          ),
        ),
        if (topTags.isNotEmpty)
          Positioned(
            top: edge,
            left: alignEnd ? null : edge,
            right: alignEnd ? edge : null,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < topTags.length; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  topTags[i],
                ],
              ],
            ),
          ),
        Positioned(
          bottom: edge,
          left: alignEnd ? towardCenter : edge,
          right: alignEnd ? edge : towardCenter,
          child: Column(
            crossAxisAlignment:
                alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: alignEnd ? TextAlign.right : TextAlign.left,
                style: AppTypography.soraRegular(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.1,
                  height: 1.25,
                  color: colors.onSurface,
                ),
              ),
              if (seed != null)
                Text(
                  '#$seed',
                  style: AppTypography.mono(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.3,
                    height: 16 / 12,
                    color: highlightSeed
                        ? colors.brandText
                        : colors.onSurfaceMuted,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Foto do jogador cortada pelo topo; sem foto, as iniciais.
class _PlayerPhoto extends StatelessWidget {
  const _PlayerPhoto({required this.player});

  final OrganizerCategoryPlayerInfo player;

  @override
  Widget build(BuildContext context) {
    final url = player.profilePhotoUrl.trim();
    final fallback = _Initials(player: player);
    if (url.isEmpty) return fallback;
    return CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      alignment: Alignment.topCenter,
      placeholder: (_, __) => fallback,
      errorWidget: (_, __, ___) => fallback,
    );
  }
}

class _Initials extends StatelessWidget {
  const _Initials({required this.player});

  final OrganizerCategoryPlayerInfo player;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final initials = player.name.trim().isEmpty ? '' : player.initials;
    return ColoredBox(
      color: colors.surfaceRaised,
      child: Align(
        alignment: const Alignment(0, -0.35),
        child: Text(
          initials,
          style: AppTypography.soraRegular(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            color: colors.onSurfaceMuted.withValues(alpha: 0.6),
          ),
        ),
      ),
    );
  }
}

/// Fase da partida ("Fase de Grupos", "WB2"…) no canto da dupla da direita.
class _RoundPill extends StatelessWidget {
  const _RoundPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: ShapeDecoration(
        color: colors.canvas.withValues(alpha: 0.8),
        shape: const StadiumBorder(),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.6,
          height: 14 / 11,
          color: colors.onSurfaceMuted,
        ),
      ),
    );
  }
}

/// "VS" no meio da capa; com placar, o placar no lugar.
class _VersusBadge extends StatelessWidget {
  const _VersusBadge({required this.score});

  final (int, int)? score;

  static const double size = 40;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final label = score == null ? 'VS' : '${score!.$1} – ${score!.$2}';
    // Sem `alignment`: um Container alinhado ocupa todo o espaço que recebe
    // (o Center da capa), e o VS virava uma faixa do tamanho da capa. Altura
    // fixa e largura do texto, com mínimo de um círculo.
    return Container(
      key: const ValueKey('match-versus-badge'),
      height: size,
      constraints: const BoxConstraints(minWidth: size),
      padding: EdgeInsets.symmetric(horizontal: score == null ? 0 : 12),
      decoration: ShapeDecoration(
        color: AppColors.brand,
        shape: StadiumBorder(
          side: BorderSide(
            color: colors.surfaceCard,
            width: 4,
            strokeAlign: BorderSide.strokeAlignOutside,
          ),
        ),
        shadows: [
          BoxShadow(
            color: AppColors.black.withValues(alpha: 0.35),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Center(
        widthFactor: 1,
        child: Text(
          label,
          style: (score == null
                  ? AppTypography.soraRegular(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      height: 20 / 14,
                      color: AppColors.black,
                    )
                  : AppTypography.mono(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      height: 20 / 14,
                      color: AppColors.black,
                    ))
              .copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({
    required this.row,
    required this.courts,
    required this.onOpen,
    required this.onAssignCourt,
    required this.assigningCourt,
  });

  final OrganizerMatchRow row;
  final List<TournamentCourt> courts;
  final VoidCallback onOpen;
  final ValueChanged<String>? onAssignCourt;
  final bool assigningCourt;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final match = row.match;
    final phase = organizerMatchCardPhaseOf(row);
    final court = _courtLabel(match);
    final muted = TextStyle(
      fontSize: 13,
      height: 18 / 13,
      color: colors.onSurfaceMuted,
    );
    final detail = _detailLabel(match, phase);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Icon(Icons.stadium_outlined,
                    size: 16, color: colors.onSurfaceMuted),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    court.isEmpty ? 'Sem quadra' : court,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: muted,
                  ),
                ),
                if (detail != null) ...[
                  const SizedBox(width: 12),
                  Text('•', style: muted.copyWith(color: colors.outline)),
                  const SizedBox(width: 12),
                  Text(
                    detail,
                    style: phase == OrganizerMatchCardPhase.live
                        ? muted.copyWith(
                            color: colors.live,
                            fontFeatures: const [
                              FontFeature.tabularFigures(),
                            ],
                          )
                        : muted,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          _actions(context, phase: phase, hasCourt: court.isNotEmpty),
        ],
      ),
    );
  }

  Widget _actions(
    BuildContext context, {
    required OrganizerMatchCardPhase phase,
    required bool hasCourt,
  }) {
    switch (phase) {
      case OrganizerMatchCardPhase.live:
      case OrganizerMatchCardPhase.onCourt:
      case OrganizerMatchCardPhase.finished:
        return OrganizerMatchStatusBadge(row: row);
      case OrganizerMatchCardPhase.scheduled:
        if (hasCourt) {
          return _AccentPillButton(label: 'Check-in', onPressed: onOpen);
        }
      case OrganizerMatchCardPhase.unscheduled:
        break;
    }
    final shortcuts = onAssignCourt == null
        ? const <TournamentCourt>[]
        : courts.take(OrganizerMatchTabletCard.maxCourtShortcuts).toList();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final court in shortcuts) ...[
          _CourtShortcut(
            label: organizerCourtShortLabel(court),
            tooltip:
                'Definir ${court.name.trim().isNotEmpty ? court.name.trim() : court.id}',
            onPressed: assigningCourt ? null : () => onAssignCourt!(court.id),
          ),
          const SizedBox(width: 8),
        ],
        _AccentPillButton(label: 'Definir quadra', onPressed: onOpen),
      ],
    );
  }

  /// Nome da quadra pela lista do torneio; sem ela, o que a partida traz.
  String _courtLabel(TournamentMatch match) {
    final id = match.courtId.trim();
    for (final court in courts) {
      if (id.isNotEmpty && court.id == id && court.name.trim().isNotEmpty) {
        return court.name.trim();
      }
    }
    return match.effectiveCourtLabel.trim();
  }

  String? _detailLabel(TournamentMatch match, OrganizerMatchCardPhase phase) {
    switch (phase) {
      case OrganizerMatchCardPhase.live:
        return _elapsedLabel(match) ?? 'Ao vivo';
      case OrganizerMatchCardPhase.onCourt:
        return 'Em quadra';
      case OrganizerMatchCardPhase.finished:
        return 'Encerrada';
      case OrganizerMatchCardPhase.unscheduled:
        return 'A programar';
      case OrganizerMatchCardPhase.scheduled:
        final time = match.scheduleTime;
        if (time == null) return 'Sem horário';
        final local = toNexagoEventLocal(time);
        final h = local.hour.toString().padLeft(2, '0');
        final m = local.minute.toString().padLeft(2, '0');
        return '$h:$m';
    }
  }

  String? _elapsedLabel(TournamentMatch match) {
    if (match.matchStartedAt != null) {
      return MatchScoringLogic.formatElapsedMmSs(
        MatchScoringLogic.elapsedSecondsFromStart(
          match.matchStartedAt,
          DateTime.now(),
        ),
      );
    }
    if (match.liveElapsedSec > 0) {
      return MatchScoringLogic.formatElapsedMmSs(match.liveElapsedSec);
    }
    return null;
  }
}

/// Atalho de quadra ("Q1"): grava a quadra sem abrir a partida.
class _CourtShortcut extends StatelessWidget {
  const _CourtShortcut({
    required this.label,
    required this.tooltip,
    required this.onPressed,
  });

  final String label;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Text(
              label,
              style: AppTypography.mono(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
                height: 16 / 12,
                color: onPressed == null
                    ? colors.onSurfaceMuted
                    : colors.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AccentPillButton extends StatelessWidget {
  const _AccentPillButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.brand,
      shape: const StadiumBorder(),
      child: InkWell(
        onTap: onPressed,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.3,
              height: 16 / 12,
              color: AppColors.black,
            ),
          ),
        ),
      ),
    );
  }
}
