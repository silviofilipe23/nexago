import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/prize_draw.dart';
import '../../domain/prize_draw_labels.dart';

/// Um requisito do apoiador (tela 02b): número, pedido, "Abrir Instagram" e
/// o botão de declarar.
class RequirementRow extends StatelessWidget {
  const RequirementRow({
    super.key,
    required this.position,
    required this.requirement,
    required this.declared,
    required this.onToggle,
    this.onOpenLink,
  });

  final int position;
  final PrizeRequirement requirement;
  final bool declared;
  final VoidCallback onToggle;

  /// `null` quando o requisito não tem @ nem link.
  final VoidCallback? onOpenLink;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final note = requirementNote(requirement);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Number(position: position, done: declared),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  requirementTitle(requirement),
                  style: AppTypography.soraRegular(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface,
                  ),
                ),
                if (note != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    note,
                    style: AppTypography.bodyS.copyWith(
                      color: colors.onSurfaceMuted,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (onOpenLink != null)
                      TextButton.icon(
                        key: ValueKey('requirement-open-${requirement.id}'),
                        onPressed: onOpenLink,
                        style: TextButton.styleFrom(
                          foregroundColor: colors.brandText,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                        ),
                        icon: const Icon(Icons.open_in_new_rounded, size: 16),
                        label: const Text('Abrir Instagram'),
                      ),
                    _DeclareChip(
                      key: ValueKey('requirement-declare-${requirement.id}'),
                      label: requirementDeclareLabel(requirement.type),
                      selected: declared,
                      onTap: onToggle,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Number extends StatelessWidget {
  const _Number({required this.position, required this.done});

  final int position;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Container(
      width: 26,
      height: 26,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? colors.win.withValues(alpha: 0.16) : colors.surfaceRaised,
        border: Border.all(
          color: done ? colors.win : colors.onSurface.withValues(alpha: 0.16),
        ),
      ),
      child: done
          ? Icon(Icons.check_rounded, size: 15, color: colors.win)
          : Text(
              '$position',
              style: AppTypography.mono(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: colors.onSurface,
              ),
            ),
    );
  }
}

class _DeclareChip extends StatelessWidget {
  const _DeclareChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Semantics(
      button: true,
      toggled: selected,
      child: Material(
        color: selected
            ? AppColors.brand.withValues(alpha: 0.14)
            : colors.surfaceRaised,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(99),
          side: BorderSide(
            color: selected
                ? AppColors.brand
                : colors.onSurface.withValues(alpha: 0.16),
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(99),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selected) ...[
                  Icon(Icons.check_rounded, size: 15, color: colors.brandText),
                  const SizedBox(width: 6),
                ],
                Text(
                  label,
                  style: AppTypography.soraRegular(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: selected ? colors.brandText : colors.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
