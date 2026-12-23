import 'package:flutter/material.dart';

import '../../../../../core/theme/app_borders.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/discovery_spotlight_models.dart';
import '../../../domain/tournament_poster_models.dart';
import '../discovery_spotlight/spotlight_tone.dart';
import 'poster_atoms.dart';

/// Categorias durante e depois do evento: linhas abertas, sem cartão.
class PosterCategoryList extends StatelessWidget {
  const PosterCategoryList({
    super.key,
    required this.categories,
    required this.onOpen,
    this.onOpenAll,
  });

  final List<PosterCategory> categories;
  final ValueChanged<PosterCategory> onOpen;
  final VoidCallback? onOpenAll;

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty) return const SizedBox.shrink();
    final colors = context.themeColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        PosterSectionHeader(
          title: 'Categorias',
          onTap: onOpenAll,
          semanticLabel: 'Ver todas as categorias',
        ),
        for (var i = 0; i < categories.length; i++) ...[
          if (i > 0)
            Divider(
              height: 1,
              thickness: 1,
              indent: AppSpacing.screenH,
              endIndent: AppSpacing.screenH,
              color: AppBorders.baseSide(colors).color,
            ),
          _CategoryRow(
            category: categories[i],
            onTap: () => onOpen(categories[i]),
          ),
        ],
      ],
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({required this.category, required this.onTap});

  /// Acima disto "Dupla feminina · Grupos + mata-mata" vira só o formato: ao
  /// lado do selo a composição seria cortada.
  static const int _maxKindLength = 28;

  final PosterCategory category;
  final VoidCallback onTap;

  String get _kindLine {
    final line = category.kindLine;
    final separator = line.indexOf(' · ');
    if (line.length <= _maxKindLength || separator < 0) return line;
    return line.substring(separator + 3);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final badge = category.rowBadge ?? '';
    final kindLine = _kindLine;
    return PosterPressable(
      onTap: onTap,
      semanticLabel: [
        category.name,
        if (category.kindLine.isNotEmpty) category.kindLine,
        if (badge.isNotEmpty) badge,
      ].join(', '),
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
                child: _CategoryNames(name: category.name, kindLine: kindLine),
              ),
              if (badge.isNotEmpty) ...[
                const SizedBox(width: 12),
                _ToneBadge(label: badge, tone: category.rowBadgeTone),
              ],
              const SizedBox(width: 12),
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

class _CategoryNames extends StatelessWidget {
  const _CategoryNames({required this.name, required this.kindLine});

  final String name;
  final String kindLine;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.soraRegular(
            fontSize: 16,
            color: colors.onSurface,
            height: 20 / 16,
          ),
        ),
        if (kindLine.isNotEmpty)
          Text(
            kindLine,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 12,
              fontWeight: FontWeight.w400,
              color: colors.onSurfaceMuted,
              height: 16 / 12,
            ),
          ),
      ],
    );
  }
}

/// Selo da linha, sem ponto: "Você joga aqui", "1 ao vivo", "Encerrada".
class _ToneBadge extends StatelessWidget {
  const _ToneBadge({required this.label, required this.tone});

  final String label;
  final SpotlightTone tone;

  @override
  Widget build(BuildContext context) {
    final isPlain =
        tone == SpotlightTone.muted || tone == SpotlightTone.neutral;
    final ink = tone == SpotlightTone.muted
        ? posterSecondary(context)
        : spotlightToneColor(context, tone);
    return Container(
      constraints: const BoxConstraints(minHeight: 24),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isPlain
            ? context.themeColors.onSurface.withValues(alpha: 0.06)
            : ink.withValues(alpha: 0.12),
        borderRadius: AppRadii.pillAll,
      ),
      child: Text(
        label,
        maxLines: 1,
        style: AppTypography.soraRegular(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: ink,
          height: 16 / 11,
        ),
      ),
    );
  }
}
