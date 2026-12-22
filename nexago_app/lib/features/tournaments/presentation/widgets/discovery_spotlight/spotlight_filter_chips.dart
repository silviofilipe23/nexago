import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';

const Duration kSpotlightFilterMotion = Duration(milliseconds: 180);

/// Duração das transições da folha; zero quando o aparelho pede menos
/// movimento.
Duration spotlightFilterMotion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : kSpotlightFilterMotion;

/// Cinza da folha. No claro o cinza do tema dá 4,3:1 na superfície da folha;
/// este passa de 4,5:1.
Color spotlightFilterMuted(BuildContext context) {
  final colors = context.themeColors;
  return colors.isDark
      ? colors.onSurfaceMuted
      : colors.onSurface.withValues(alpha: 0.72);
}

/// Título de um grupo da folha, com o valor atual à direita.
class SpotlightFilterGroup extends StatelessWidget {
  const SpotlightFilterGroup({
    super.key,
    required this.title,
    required this.child,
    this.valueLabel,
    this.isFiltering = false,
  });

  final String title;

  /// "Qualquer", "05/01", "R$ 120".
  final String? valueLabel;

  /// Laranja no valor: o grupo está filtrando.
  final bool isFiltering;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final value = valueLabel;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: AppTypography.titleS.copyWith(
                        height: 20 / 14,
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                ),
                if (value != null)
                  Text(
                    value,
                    style: AppTypography.mono(
                      fontSize: 13,
                      height: 20 / 13,
                      color: isFiltering
                          ? colors.brandText
                          : spotlightFilterMuted(context),
                    ),
                  ),
              ],
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// Fileira de chips que rola para o lado quando não cabe.
class SpotlightFilterChipRow extends StatelessWidget {
  const SpotlightFilterChipRow({super.key, required this.chips});

  final List<SpotlightFilterChip> chips;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        6,
        AppSpacing.screenH,
        0,
      ),
      child: Row(
        children: [
          for (var i = 0; i < chips.length; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.sm),
            chips[i],
          ],
        ],
      ),
    );
  }
}

/// Chip da folha. Selecionado em laranja quer dizer "isto está filtrando"; a
/// opção padrão ([isDefault]) selecionada fica em claro neutro.
class SpotlightFilterChip extends StatelessWidget {
  const SpotlightFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.isDefault = false,
  });

  final String label;
  final bool selected;
  final bool isDefault;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final (Color fill, Color border, Color ink) = switch ((
      selected,
      isDefault,
    )) {
      (false, _) => (
          colors.onSurface.withValues(alpha: 0.06),
          colors.onSurface.withValues(alpha: 0.14),
          colors.onSurface,
        ),
      (true, true) => (colors.onSurface, colors.onSurface, colors.canvas),
      (true, false) => (AppColors.brand, AppColors.brand, AppColors.black),
    };

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      // O chip desenha 44; os 2 de cada lado completam o alvo de 48.
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Material(
            color: fill,
            animationDuration: spotlightFilterMotion(context),
            shape: StadiumBorder(side: BorderSide(color: border)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 44),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Center(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: AppTypography.soraRegular(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
