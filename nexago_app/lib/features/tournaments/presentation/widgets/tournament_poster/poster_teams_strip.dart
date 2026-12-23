import 'package:flutter/material.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/tournament_poster_models.dart';
import 'poster_atoms.dart';

/// "Quem já está dentro": as equipes inscritas numa faixa que desliza.
class PosterTeamsStrip extends StatelessWidget {
  const PosterTeamsStrip({
    super.key,
    required this.preview,
    required this.onOpenAll,
    this.onOpenTeam,
  });

  final PosterTeamsPreview preview;
  final VoidCallback onOpenAll;

  /// Nulo = tocar numa equipe abre a lista inteira.
  final ValueChanged<PosterTeam>? onOpenTeam;

  @override
  Widget build(BuildContext context) {
    if (preview.teams.isEmpty) return const SizedBox.shrink();
    final openTeam = onOpenTeam;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PosterSectionHeader(
          title: 'Quem já está dentro',
          onTap: onOpenAll,
          semanticLabel: 'Quem já está dentro, ver todas as inscrições',
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.screenH,
            vertical: 4,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              for (final team in preview.teams)
                _TeamTile(
                  team: team,
                  onTap: openTeam == null ? onOpenAll : () => openTeam(team),
                ),
              if (preview.moreCount > 0)
                _MoreTile(count: preview.moreCount, onTap: onOpenAll),
            ],
          ),
        ),
      ],
    );
  }
}

const double _avatarSize = 48;

class _TeamTile extends StatelessWidget {
  const _TeamTile({required this.team, required this.onTap});

  static const double _width = 100;

  /// Trio em diante: os avatares encolhem e se sobrepõem mais, para caber.
  static const double _crowdAvatarSize = 40;
  static const double _crowdOverlap = 16;
  static const int _crowdMax = 3;

  final PosterTeam team;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isCrowd = team.members.length > 2;
    return PosterPressable(
      onTap: onTap,
      semanticLabel: team.fullName,
      child: SizedBox(
        width: _width,
        child: Column(
          children: [
            SizedBox(
              height: _avatarSize,
              child: Center(
                child: isCrowd
                    ? PosterAvatarStack(
                        avatars: team.members,
                        size: _crowdAvatarSize,
                        overlap: _crowdOverlap,
                        maxCount: _crowdMax,
                      )
                    : PosterAvatarStack(avatars: team.members),
              ),
            ),
            const SizedBox(height: 12),
            _TileLabel(team.label),
          ],
        ),
      ),
    );
  }
}

class _MoreTile extends StatelessWidget {
  const _MoreTile({required this.count, required this.onTap});

  static const double _width = 88;

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return PosterPressable(
      onTap: onTap,
      semanticLabel: 'Mais $count, ver todas',
      child: SizedBox(
        width: _width,
        child: Column(
          children: [
            Container(
              width: _avatarSize,
              height: _avatarSize,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.onSurface,
                shape: BoxShape.circle,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '+$count',
                  maxLines: 1,
                  style: AppTypography.mono(
                    fontSize: 13,
                    color: colors.canvas,
                    height: 16 / 13,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const _TileLabel('Ver todas'),
          ],
        ),
      ),
    );
  }
}

class _TileLabel extends StatelessWidget {
  const _TileLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: AppTypography.soraRegular(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: posterSecondary(context),
        height: 16 / 12,
      ),
    );
  }
}
