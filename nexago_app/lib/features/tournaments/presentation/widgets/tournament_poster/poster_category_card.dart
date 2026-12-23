import 'package:flutter/material.dart';

import '../../../../../core/theme/app_borders.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/tournament_poster_category_time.dart';
import '../../../domain/tournament_poster_models.dart';
import 'poster_atoms.dart';
import 'poster_category_marks.dart';
import 'poster_category_spots.dart';

/// Cartão de uma categoria. O corpo marca a categoria (ou abre a folha, quando
/// não dá para se inscrever nela); o rodapé sempre abre a folha.
///
/// Precisa de um `IntrinsicHeight` em volta (o corpo estica para os rodapés se
/// alinharem): nada de `LayoutBuilder` aqui.
class PosterCategoryCard extends StatelessWidget {
  const PosterCategoryCard({
    super.key,
    required this.category,
    required this.onToggle,
    required this.onDetails,
  });

  static const double _ringWidth = 2;

  final PosterCategory category;
  final VoidCallback onToggle;
  final VoidCallback onDetails;

  String get _semanticLabel {
    final prize = category.prizeLabel;
    return [
      category.name,
      if (category.chipLabel != null) category.chipLabel!,
      if (_whenOf(category) case final start?) start,
      category.kindLine,
      '${category.priceLabel} ${category.priceCaption}'.trim(),
      if (prize != null) '$prize em prêmios',
      category.spotsLabel,
      if (!category.selectable) 'Ver detalhes',
    ].where((part) => part.isNotEmpty).join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final selectable = category.selectable;
    final surface = context.themeColors.surfaceRaised;
    return AnimatedContainer(
      duration: posterPickDurationOf(context),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: category.isDimmed ? surface.withValues(alpha: 0.5) : surface,
        borderRadius: AppRadii.xlAll,
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: AppRadii.xlAll,
        border: Border.all(
          color: AppColors.brand.withValues(alpha: category.selected ? 1 : 0),
          width: _ringWidth,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: PosterPressable(
              onTap: selectable ? onToggle : onDetails,
              semanticLabel: _semanticLabel,
              selected: selectable ? category.selected : null,
              child: _CardBody(category: category),
            ),
          ),
          _CardFooter(category: category, onTap: onDetails),
        ],
      ),
    );
  }
}

String? _whenOf(PosterCategory category) => switch (category.startsAt) {
  final startsAt? => posterStartOf(startsAt).label,
  null => null,
};

class _CardBody extends StatelessWidget {
  const _CardBody({required this.category});

  final PosterCategory category;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final ink = category.isDimmed ? colors.onSurfaceMuted : colors.onSurface;
    final line = _whenOf(category) ?? category.kindLine;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardTopRow(category: category),
          const SizedBox(height: 12),
          Text(
            category.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: ink,
              letterSpacing: -0.4,
              height: 24 / 18,
            ),
          ),
          if (line.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              line,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.soraRegular(
                fontSize: 13,
                fontWeight: FontWeight.w400,
                color: colors.onSurfaceMuted,
                height: 20 / 13,
              ),
            ),
          ],
          const SizedBox(height: 16),
          // Nome de uma linha ao lado de nome de duas: preço e vagas descem
          // juntos em todos os cartões.
          const Spacer(),
          _CardAmounts(category: category, ink: ink),
          const SizedBox(height: 16),
          PosterCategorySpots(category: category, ink: ink),
        ],
      ),
    );
  }
}

class _CardTopRow extends StatelessWidget {
  const _CardTopRow({required this.category});

  final PosterCategory category;

  @override
  Widget build(BuildContext context) {
    final chip = category.chipLabel?.trim() ?? '';
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 28),
      child: Row(
        children: [
          Expanded(
            child: chip.isEmpty
                ? const SizedBox.shrink()
                : Align(
                    alignment: Alignment.centerLeft,
                    child: PosterToneChip(label: chip, tone: category.chipTone),
                  ),
          ),
          if (category.selectable) ...[
            const SizedBox(width: 12),
            PosterPickMark(selected: category.selected),
          ],
        ],
      ),
    );
  }
}

class _CardAmounts extends StatelessWidget {
  const _CardAmounts({required this.category, required this.ink});

  final PosterCategory category;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    final prize = category.prizeLabel;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _Amount(
            value: category.priceLabel,
            caption: category.priceCaption,
            ink: ink,
          ),
        ),
        if (prize != null) ...[
          const SizedBox(width: 12),
          Expanded(
            child: _Amount(
              value: prize,
              caption: 'em prêmios',
              ink: ink,
              isMain: false,
            ),
          ),
        ],
      ],
    );
  }
}

class _Amount extends StatelessWidget {
  const _Amount({
    required this.value,
    required this.caption,
    required this.ink,
    this.isMain = true,
  });

  static const double _lineHeight = 28;

  final String value;
  final String caption;
  final Color ink;

  /// O preço; o prêmio fica menor, na mesma linha de base.
  final bool isMain;

  @override
  Widget build(BuildContext context) {
    final fontSize = isMain ? 22.0 : 16.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            maxLines: 1,
            style: AppTypography.soraRegular(
              fontSize: fontSize,
              fontWeight: isMain ? FontWeight.w800 : FontWeight.w700,
              color: ink,
              letterSpacing: isMain ? -0.5 : -0.3,
              height: _lineHeight / fontSize,
            ),
          ),
        ),
        if (caption.isNotEmpty)
          Text(
            caption,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 12,
              fontWeight: FontWeight.w400,
              color: context.themeColors.onSurfaceMuted,
              height: 16 / 12,
            ),
          ),
      ],
    );
  }
}

class _CardFooter extends StatelessWidget {
  const _CardFooter({required this.category, required this.onTap});

  final PosterCategory category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final hasPrize = category.prizeLabel != null || category.prizes.isNotEmpty;
    final label = hasPrize ? 'Prêmios, grupos e jogos' : 'Grupos e jogos';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: PosterPressable(
        onTap: onTap,
        semanticLabel: '$label, ${category.name}',
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          decoration: BoxDecoration(
            border: Border(top: AppBorders.baseSide(colors)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.soraRegular(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: posterSecondary(context),
                    height: 20 / 13,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: posterSecondary(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
