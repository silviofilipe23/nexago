import 'package:flutter/material.dart';

import '../theme/app_motion.dart';
import '../theme/app_radii.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';

/// Cor do segmento selecionado.
enum NexaSegmentedTone {
  /// Laranja cheio (padrão).
  brand,

  /// Vidro neutro: para telas em que o laranja já é de outra ação.
  neutral,
}

class NexaSegment<T> {
  const NexaSegment({required this.value, required this.label});

  final T value;
  final String label;
}

/// Segmented control padrão NexaGO — substitui as variantes locais de
/// descoberta, ranking e inscrição.
class NexaSegmentedControl<T> extends StatelessWidget {
  const NexaSegmentedControl({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.tone = NexaSegmentedTone.brand,
  });

  final List<NexaSegment<T>> segments;
  final T selected;
  final ValueChanged<T> onChanged;
  final NexaSegmentedTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final (selectedFill, selectedText) = switch (tone) {
      NexaSegmentedTone.brand => (colors.brand, colors.black),
      NexaSegmentedTone.neutral => (
          colors.onSurface.withValues(alpha: 0.16),
          colors.onSurface,
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: AppRadii.xlAll,
      ),
      child: Row(
        children: [
          for (final segment in segments)
            Expanded(
              child: Semantics(
                button: true,
                selected: segment.value == selected,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (segment.value != selected) onChanged(segment.value);
                  },
                  // O respiro vertical fica dentro do toque: o alvo é a altura
                  // inteira do controle, não só a pílula.
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                    child: AnimatedContainer(
                      duration: AppMotion.base,
                      curve: AppMotion.curve,
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.sm + 2,
                      ),
                      decoration: BoxDecoration(
                        color: segment.value == selected
                            ? selectedFill
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(AppRadii.xl - 4),
                      ),
                      child: Text(
                        segment.label,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.labelL.copyWith(
                          color: segment.value == selected
                              ? selectedText
                              : colors.onSurfaceMuted,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
