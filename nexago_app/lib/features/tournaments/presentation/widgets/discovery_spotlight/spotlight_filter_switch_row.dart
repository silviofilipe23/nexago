import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import 'spotlight_filter_chips.dart';

/// Linha com interruptor; a linha inteira liga e desliga.
class SpotlightFilterSwitchRow extends StatelessWidget {
  const SpotlightFilterSwitchRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    void toggle() => onChanged(!value);
    return Semantics(
      // Sem `enabled`, o iOS lê o interruptor como desativado.
      enabled: true,
      toggled: value,
      label: label,
      onTap: toggle,
      excludeSemantics: true,
      child: InkWell(
        onTap: toggle,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenH,
              vertical: 6,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: AppTypography.titleS.copyWith(
                      height: 20 / 14,
                      color: context.themeColors.onSurface,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                _SwitchKnob(value: value),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SwitchKnob extends StatelessWidget {
  const _SwitchKnob({required this.value});

  final bool value;

  @override
  Widget build(BuildContext context) {
    final duration = spotlightFilterMotion(context);
    return AnimatedContainer(
      duration: duration,
      width: 52,
      height: 32,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        borderRadius: AppRadii.pillAll,
        color: value
            ? AppColors.brand
            : context.themeColors.onSurface.withValues(alpha: 0.22),
      ),
      child: AnimatedAlign(
        duration: duration,
        curve: Curves.easeOut,
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        child: const SizedBox.square(
          dimension: 26,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}
