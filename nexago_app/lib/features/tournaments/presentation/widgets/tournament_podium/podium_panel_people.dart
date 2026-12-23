import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/podium/tournament_podium_view.dart';
import '../../../domain/tournament_poster_models.dart';
import '../tournament_poster/poster_atoms.dart';

/// Quem jogou, em pílulas de duas colunas; a última sozinha ocupa a linha.
///
/// Não são botões: a tela não tem o id do atleta para abrir o perfil.
class PodiumAthleteGrid extends StatelessWidget {
  const PodiumAthleteGrid({super.key, required this.athletes});

  static const int _columns = 2;

  final List<PodiumAthleteView> athletes;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < athletes.length; i += _columns) ...[
          if (i > 0) const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(child: _AthletePill(athlete: athletes[i])),
              if (i + 1 < athletes.length) ...[
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: _AthletePill(athlete: athletes[i + 1])),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

class _AthletePill extends StatelessWidget {
  const _AthletePill({required this.athlete});

  static const double _height = 52;

  /// O disco já traz 3 de anel na cor da pílula: 42 desenham 36.
  static const double _discSize = 42;
  static const double _discInset = 5;

  final PodiumAthleteView athlete;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Container(
      constraints: const BoxConstraints(minHeight: _height),
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: AppRadii.pillAll,
      ),
      padding: const EdgeInsets.fromLTRB(_discInset, 0, AppSpacing.lg, 0),
      child: Row(
        children: [
          PosterAvatarStack(
            avatars: [
              PosterAvatar(
                initials: athlete.initials,
                photoUrl: athlete.photoUrl,
              ),
            ],
            size: _discSize,
            ringColor: colors.surfaceRaised,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              athlete.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.soraRegular(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: colors.onSurface,
                height: 20 / 14,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Dani Farias · Melhor jogadora, eleita por votação".
class PodiumAwardRow extends StatelessWidget {
  const PodiumAwardRow({super.key, required this.award, this.onTap});

  static const double _minHeight = 52;
  static const double _discSize = 36;
  static const double _starSize = 20;
  static const double _arrowSize = 22;

  final PodiumAwardView award;

  /// Abre o resultado da votação. Nulo tira a seta e o toque.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _minHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        child: Row(
          children: [
            Container(
              width: _discSize,
              height: _discSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.onSurface,
              ),
              child: Icon(
                Icons.star_rounded,
                size: _starSize,
                color: colors.canvas,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(child: _text(context)),
            if (onTap != null) ...[
              const SizedBox(width: AppSpacing.sm),
              Icon(
                Icons.chevron_right_rounded,
                size: _arrowSize,
                color: colors.onSurfaceMuted,
              ),
            ],
          ],
        ),
      ),
    );
    if (onTap == null) return MergeSemantics(child: row);
    return PosterPressable(
      onTap: onTap,
      semanticLabel: '${award.athleteName}, ${award.caption}',
      child: row,
    );
  }

  Widget _text(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          award.athleteName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.soraRegular(
            fontSize: 15,
            color: context.themeColors.onSurface,
            height: 20 / 15,
          ),
        ),
        Text(
          award.caption,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.soraRegular(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: posterSecondary(context),
            height: 17 / 13,
          ),
        ),
      ],
    );
  }
}
