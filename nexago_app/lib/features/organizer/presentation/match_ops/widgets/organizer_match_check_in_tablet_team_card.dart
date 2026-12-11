import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';

import '../../../domain/category_ops/category_ops_models.dart';
import '../../../domain/match_ops/match_ops_models.dart';
import 'organizer_match_live_table_widgets.dart' show LiveTableTeamData;

/// Uma dupla no check-in do tablet.
class CheckInTabletSide {
  const CheckInTabletSide({
    required this.key,
    required this.letter,
    required this.team,
    required this.status,
    required this.onCheckIn,
    required this.onUndo,
    required this.onWo,
    this.seed,
    this.updating = false,
  });

  /// `teamA` / `teamB`, como no documento da partida.
  final String key;

  /// `A` / `B`.
  final String letter;
  final LiveTableTeamData team;
  final MatchCheckInStatus status;
  final VoidCallback onCheckIn;
  final VoidCallback onUndo;
  final VoidCallback onWo;
  final int? seed;
  final bool updating;
}

/// Cartão de uma dupla: as fotos dos dois atletas lado a lado, o estado do
/// check-in e as ações (confirmar, desfazer, W.O.).
class CheckInTabletTeamCard extends StatelessWidget {
  const CheckInTabletTeamCard({super.key, required this.side});

  final CheckInTabletSide side;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final status = side.status;
    final present = status == MatchCheckInStatus.present;
    final wo = status == MatchCheckInStatus.wo;
    final border = present
        ? BorderSide(color: AppColors.win.withValues(alpha: 0.5), width: 2)
        : wo
            ? BorderSide(color: AppColors.live.withValues(alpha: 0.4))
            : BorderSide(color: colors.onSurface.withValues(alpha: 0.1));
    final seed = side.seed;

    return Container(
      key: ValueKey('check-in-team-${side.key}'),
      clipBehavior: Clip.antiAlias,
      decoration: ShapeDecoration(
        color: colors.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 240,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: _Portrait(player: side.team.player1)),
                    Expanded(child: _Portrait(player: side.team.player2)),
                  ],
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        colors.surfaceCard,
                        Colors.black.withValues(alpha: 0.2),
                        Colors.black.withValues(alpha: 0.45),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  top: 12,
                  left: 12,
                  right: 12,
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.8),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          seed == null
                              ? 'DUPLA ${side.letter}'
                              : 'DUPLA ${side.letter} · SEED $seed',
                          style: AppTypography.mono(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.brand,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                      const Spacer(),
                      _StatusBadge(status: status),
                    ],
                  ),
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 12,
                  child: Text(
                    side.team.label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.soraRegular(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: colors.onSurface,
                      height: 1.15,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ArrivalLine(status: status),
                const SizedBox(height: 12),
                _Actions(side: side),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Portrait extends StatelessWidget {
  const _Portrait({required this.player});

  final OrganizerCategoryPlayerInfo player;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final url = player.profilePhotoUrl.trim();
    final fallback = ColoredBox(
      color: colors.surfaceRaised,
      child: Center(
        child: Text(
          player.initials,
          style: AppTypography.soraRegular(
            fontSize: 40,
            fontWeight: FontWeight.w700,
            color: colors.onSurfaceMuted,
          ),
        ),
      ),
    );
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

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final MatchCheckInStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final (label, fill, text) = switch (status) {
      MatchCheckInStatus.present => (
          'Check-in feito',
          AppColors.win.withValues(alpha: 0.2),
          colors.readableTone(AppColors.win),
        ),
      MatchCheckInStatus.wo => (
          'W.O. registrado',
          AppColors.live.withValues(alpha: 0.2),
          colors.readableTone(AppColors.live),
        ),
      MatchCheckInStatus.pending => (
          'Aguardando',
          colors.surfaceRaised,
          colors.onSurfaceMuted
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: AppTypography.soraRegular(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: text,
        ),
      ),
    );
  }
}

class _ArrivalLine extends StatelessWidget {
  const _ArrivalLine({required this.status});

  final MatchCheckInStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final (icon, label, tone) = switch (status) {
      MatchCheckInStatus.present => (
          Icons.check_circle_rounded,
          'Em quadra · pronta',
          colors.readableTone(AppColors.win),
        ),
      MatchCheckInStatus.wo => (
          Icons.cancel_rounded,
          'Ausente após a tolerância',
          colors.readableTone(AppColors.live),
        ),
      MatchCheckInStatus.pending => (
          Icons.schedule_rounded,
          'Ainda não chegou',
          colors.onSurfaceMuted
        ),
    };
    return Row(
      children: [
        Icon(icon, size: 16, color: tone),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            label,
            style: AppTypography.soraRegular(fontSize: 13, color: tone),
          ),
        ),
      ],
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.side});

  final CheckInTabletSide side;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final status = side.status;
    if (side.updating) {
      return const SizedBox(
        height: 44,
        child: Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    // W.O. já foi para o servidor: não há o que desfazer daqui.
    if (status == MatchCheckInStatus.wo) return const SizedBox(height: 44);

    const pillShape = StadiumBorder();
    final textStyle = AppTypography.soraRegular(
      fontSize: 14,
      fontWeight: FontWeight.w600,
    );
    if (status == MatchCheckInStatus.present) {
      return FilledButton.icon(
        key: ValueKey('check-in-undo-${side.key}'),
        onPressed: side.onUndo,
        icon: const Icon(Icons.undo_rounded, size: 18),
        label: const Text('Desfazer'),
        style: FilledButton.styleFrom(
          backgroundColor: colors.surfaceRaised,
          foregroundColor: colors.onSurface,
          minimumSize: const Size.fromHeight(44),
          shape: pillShape,
          textStyle: textStyle,
        ),
      );
    }
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: FilledButton.icon(
            key: ValueKey('check-in-confirm-${side.key}'),
            onPressed: side.onCheckIn,
            icon: const Icon(Icons.how_to_reg_rounded, size: 18),
            label: const Text('Confirmar check-in'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.brand,
              foregroundColor: AppColors.black,
              minimumSize: const Size.fromHeight(44),
              shape: pillShape,
              textStyle: textStyle,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton(
            key: ValueKey('check-in-wo-${side.key}'),
            onPressed: side.onWo,
            style: OutlinedButton.styleFrom(
              backgroundColor: AppColors.live.withValues(alpha: 0.15),
              foregroundColor: colors.readableTone(AppColors.live),
              side: BorderSide(color: AppColors.live.withValues(alpha: 0.3)),
              minimumSize: const Size.fromHeight(44),
              shape: pillShape,
              textStyle: AppTypography.soraRegular(
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: const Text('W.O.'),
          ),
        ),
      ],
    );
  }
}
