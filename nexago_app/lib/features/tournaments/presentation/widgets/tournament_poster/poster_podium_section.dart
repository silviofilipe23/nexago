import 'package:flutter/material.dart';

import '../../../../../core/theme/app_borders.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/tournament_poster_models.dart';
import 'poster_atoms.dart';

/// Pódio das categorias com final decidida: quem ficou em 1º em cada uma.
class PosterPodiumSection extends StatelessWidget {
  const PosterPodiumSection({
    super.key,
    required this.entries,
    required this.onOpenPodium,
  });

  /// Categorias mostradas na tela; o resto fica na tela do pódio.
  static const int _maxEntries = 3;

  final List<PosterPodiumEntry> entries;
  final VoidCallback onOpenPodium;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return const SizedBox.shrink();
    final shown = entries.take(_maxEntries).toList(growable: false);
    final divider = Divider(
      height: 1,
      thickness: 1,
      indent: AppSpacing.screenH,
      endIndent: AppSpacing.screenH,
      color: AppBorders.baseSide(context.themeColors).color,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        PosterSectionHeader(
          title: 'Pódio',
          onTap: onOpenPodium,
          semanticLabel: 'Ver o pódio completo',
        ),
        for (var i = 0; i < shown.length; i++) ...[
          if (i > 0) divider,
          _ChampionRow(entry: shown[i], onTap: onOpenPodium),
        ],
        if (entries.length > _maxEntries) ...[
          divider,
          _SeeAllRow(onTap: onOpenPodium),
        ],
      ],
    );
  }
}

class _ChampionRow extends StatelessWidget {
  const _ChampionRow({required this.entry, required this.onTap});

  final PosterPodiumEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return PosterPressable(
      onTap: onTap,
      semanticLabel: '${entry.categoryName}, 1º lugar: ${entry.championLabel}',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 72),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.screenH,
            vertical: 12,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _CategoryLine(name: entry.categoryName),
                    const SizedBox(height: 4),
                    Text(
                      entry.championLabel,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.soraRegular(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: colors.onSurface,
                        height: 24 / 18,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ],
                ),
              ),
              if (entry.players.isNotEmpty) ...[
                const SizedBox(width: 12),
                PosterAvatarStack(
                  avatars: entry.players,
                  // Trio e quarteto se sobrepõem mais para sobrar nome.
                  overlap: entry.players.length > 2 ? 24 : 4,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Troféu e nome da categoria.
class _CategoryLine extends StatelessWidget {
  const _CategoryLine({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Row(
      children: [
        Icon(Icons.emoji_events_rounded, size: 16, color: colors.brandText),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: colors.onSurfaceMuted,
              height: 16 / 12,
            ),
          ),
        ),
      ],
    );
  }
}

class _SeeAllRow extends StatelessWidget {
  const _SeeAllRow({required this.onTap});

  static const String _label = 'Ver todas as categorias';

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return PosterPressable(
      onTap: onTap,
      semanticLabel: _label,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _label,
                  style: AppTypography.soraRegular(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface,
                    height: 20 / 14,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 22,
                color: colors.onSurfaceMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
