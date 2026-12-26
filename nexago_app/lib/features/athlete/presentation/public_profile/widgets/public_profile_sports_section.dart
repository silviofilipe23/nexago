import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/athlete_public_profile_models.dart';
import 'public_profile_palette.dart';
import 'public_profile_section_parts.dart';
import 'public_profile_snap_strip.dart';

/// Um cartão por esporte, com o nível e a posição no ranking. O principal vem
/// primeiro e em destaque.
class PublicProfileSportsSection extends StatelessWidget {
  const PublicProfileSportsSection({super.key, required this.sports});

  static const double _cardWidth = 292;

  final List<AthletePublicSportEntry> sports;

  @override
  Widget build(BuildContext context) {
    if (sports.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final room = constraints.maxWidth - kPublicProfileCardMargin * 2;
        return PublicProfileSnapStrip(
          label: 'Esportes',
          // Um esporte só ocupa a linha: não há outro para espiar.
          itemExtent: sports.length == 1 ? room : math.min(_cardWidth, room),
          gap: 10,
          margin: kPublicProfileCardMargin,
          children: [for (final sport in sports) _SportCard(sport: sport)],
        );
      },
    );
  }
}

class _SportCard extends StatelessWidget {
  const _SportCard({required this.sport});

  static const double _minHeight = 156;

  final AthletePublicSportEntry sport;

  @override
  Widget build(BuildContext context) {
    final palette = PublicProfilePalette.of(context);
    final position = sport.rankingPosition;
    return Container(
      constraints: const BoxConstraints(minHeight: _minHeight),
      padding: const EdgeInsets.fromLTRB(18, 17, 18, 18),
      decoration: BoxDecoration(
        color: sport.isPrimary ? palette.tileStrong : palette.tile,
        borderRadius: AppRadii.xlAll,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  sport.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.soraRegular(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                    height: 24 / 18,
                    color: palette.ink,
                  ),
                ),
              ),
              if (sport.isPrimary) const _PrimaryPill(),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _Label('Nível'),
                    Text(
                      sport.levelLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.soraRegular(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                        height: 21 / 16,
                        color: palette.ink,
                      ),
                    ),
                    const SizedBox(height: 9),
                    _LevelBar(
                      segments: sport.levelSegments,
                      isPrimary: sport.isPrimary,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const _Label('Ranking'),
                  const SizedBox(height: 5),
                  Text(
                    position == null ? '—' : '#$position',
                    semanticsLabel:
                        position == null ? 'sem posição' : '$positionº',
                    maxLines: 1,
                    style: AppTypography.mono(
                      fontSize: 42,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -3,
                      height: 30 / 42,
                      color: position == null ? palette.tileMuted : palette.ink,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: AppTypography.soraRegular(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          height: 16 / 12,
          color: PublicProfilePalette.of(context).tileMuted,
        ),
      );
}

class _PrimaryPill extends StatelessWidget {
  const _PrimaryPill();

  @override
  Widget build(BuildContext context) {
    final palette = PublicProfilePalette.of(context);
    return Container(
      margin: const EdgeInsets.only(left: AppSpacing.sm),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: palette.ink,
        borderRadius: AppRadii.pillAll,
      ),
      child: Text(
        'Principal',
        style: AppTypography.soraRegular(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          height: 14 / 11,
          color: palette.onInk,
        ),
      ),
    );
  }
}

class _LevelBar extends StatelessWidget {
  const _LevelBar({required this.segments, required this.isPrimary});

  final int segments;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    final palette = PublicProfilePalette.of(context);
    final on = isPrimary ? AppColors.brand : palette.ink;
    return Semantics(
      label: 'Nível $segments de $athleteLevelSegmentCount',
      child: Row(
        children: [
          for (var i = 0; i < athleteLevelSegmentCount; i++)
            Container(
              width: 17,
              height: 9,
              margin: const EdgeInsets.only(right: AppSpacing.xs),
              decoration: BoxDecoration(
                color: i < segments ? on : palette.off,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
        ],
      ),
    );
  }
}
