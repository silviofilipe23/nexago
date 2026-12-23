import 'package:flutter/material.dart';

import '../../../../../core/theme/app_borders.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/discovery_spotlight_models.dart';
import '../../../domain/tournament_poster_models.dart';
import '../discovery_spotlight/spotlight_tone.dart';
import 'poster_atoms.dart';
import 'poster_category_spots.dart';

const _pickDuration = Duration(milliseconds: 160);

Duration _pickDurationOf(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : _pickDuration;

/// Cartão de uma categoria. O corpo marca a categoria (ou abre a folha, quando
/// não dá para se inscrever nela); o rodapé sempre abre a folha.
///
/// Fica dentro de um `IntrinsicHeight`: nada de `LayoutBuilder` aqui.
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
    return AnimatedContainer(
      duration: _pickDurationOf(context),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: context.themeColors.surfaceRaised,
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
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          PosterPressable(
            onTap: selectable ? onToggle : onDetails,
            semanticLabel: _semanticLabel,
            selected: selectable ? category.selected : null,
            child: _CardBody(category: category),
          ),
          _CardFooter(category: category, onTap: onDetails),
        ],
      ),
    );
  }
}

class _CardBody extends StatelessWidget {
  const _CardBody({required this.category});

  final PosterCategory category;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final ink = category.blockedMessage == null
        ? colors.onSurface
        : posterSecondary(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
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
          if (category.kindLine.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              category.kindLine,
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
          const SizedBox(height: 20),
          _CardAmounts(category: category, ink: ink),
          const SizedBox(height: 20),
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
      constraints: const BoxConstraints(minHeight: _PickMark.size),
      child: Row(
        children: [
          Expanded(
            child: chip.isEmpty
                ? const SizedBox.shrink()
                : Align(
                    alignment: Alignment.centerLeft,
                    child: _ToneChip(label: chip, tone: category.chipTone),
                  ),
          ),
          if (category.selectable) ...[
            const SizedBox(width: 12),
            _PickMark(selected: category.selected),
          ],
        ],
      ),
    );
  }
}

class _ToneChip extends StatelessWidget {
  const _ToneChip({required this.label, required this.tone});

  final String label;
  final SpotlightTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final isPlain =
        tone == SpotlightTone.muted || tone == SpotlightTone.neutral;
    // No claro o cinza do tema não alcança 4,5:1 sobre o fundo do selo.
    final plainInk = colors.isDark
        ? posterSecondary(context)
        : colors.onSurface;
    return Container(
      constraints: const BoxConstraints(minHeight: 24),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isPlain
            ? colors.onSurface.withValues(alpha: 0.08)
            : spotlightToneOnPhoto(tone).withValues(alpha: 0.12),
        borderRadius: AppRadii.pillAll,
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.soraRegular(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: isPlain ? plainInk : spotlightToneColor(context, tone),
          height: 14 / 11,
        ),
      ),
    );
  }
}

/// Bolinha de seleção.
class _PickMark extends StatelessWidget {
  const _PickMark({required this.selected});

  static const double size = 28;

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final idle = context.themeColors.onSurface.withValues(alpha: 0.28);
    return AnimatedContainer(
      duration: _pickDurationOf(context),
      curve: Curves.easeOut,
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.brand.withValues(alpha: selected ? 1 : 0),
        border: Border.all(color: selected ? AppColors.brand : idle, width: 2),
      ),
      child: selected
          ? const Icon(Icons.check_rounded, size: 18, color: AppColors.black)
          : null,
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
            child: _Amount(value: prize, caption: 'em prêmios', ink: ink),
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
  });

  final String value;
  final String caption;
  final Color ink;

  @override
  Widget build(BuildContext context) {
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
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: ink,
              letterSpacing: -0.5,
              height: 28 / 22,
            ),
          ),
        ),
        if (caption.isNotEmpty)
          Text(
            caption,
            maxLines: 1,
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
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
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
                  maxLines: 1,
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
