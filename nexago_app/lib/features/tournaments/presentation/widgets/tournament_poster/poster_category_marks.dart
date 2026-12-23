import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/discovery_spotlight_models.dart';
import '../discovery_spotlight/spotlight_tone.dart';
import 'poster_atoms.dart';

// Selo e círculo de escolha das categorias: cartão, lista e folha.

const _pickDuration = Duration(milliseconds: 160);

Duration posterPickDurationOf(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : _pickDuration;

/// Selo sem ponto: "Você pode jogar", "Só masculino", "Encerrada".
class PosterToneChip extends StatelessWidget {
  const PosterToneChip({super.key, required this.label, required this.tone});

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
        maxLines: 2,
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
class PosterPickMark extends StatelessWidget {
  const PosterPickMark({super.key, required this.selected, this.size = 28});

  final bool selected;
  final double size;

  @override
  Widget build(BuildContext context) {
    final idle = context.themeColors.onSurface.withValues(alpha: 0.4);
    return AnimatedContainer(
      duration: posterPickDurationOf(context),
      curve: Curves.easeOut,
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.brand.withValues(alpha: selected ? 1 : 0),
        border: Border.all(color: selected ? AppColors.brand : idle, width: 2),
      ),
      child: selected
          ? Icon(Icons.check_rounded, size: size * 0.64, color: AppColors.black)
          : null,
    );
  }
}
