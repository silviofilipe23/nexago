import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../professor_links/presentation/widgets/professor_links_ui.dart';
import '../../../../ranking/presentation/widgets/ranking_pressable.dart';
import 'professor_profile_style.dart';

enum ProfessorProfileButtonTone { primary, secondary, pending }

/// Botão em pílula de 58 px da doca e da folha. Sem [onPressed] fica
/// desligado, mas continua lido como botão.
class ProfessorProfileButton extends StatelessWidget {
  const ProfessorProfileButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.tone = ProfessorProfileButtonTone.primary,
    this.icon,
    this.loading = false,
  });

  static const double height = 58;

  final String label;
  final VoidCallback? onPressed;
  final ProfessorProfileButtonTone tone;
  final IconData? icon;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final (background, ink) = switch (tone) {
      ProfessorProfileButtonTone.primary => (
        AppColors.brand,
        ProfessorLinksStyle.onBrand,
      ),
      ProfessorProfileButtonTone.secondary => (
        Color.alphaBlend(ProfessorLinksStyle.line2(colors), colors.canvas),
        colors.onSurface,
      ),
      ProfessorProfileButtonTone.pending => (
        Color.alphaBlend(
          AppColors.pending.withValues(alpha: 0.17),
          colors.canvas,
        ),
        colors.pending,
      ),
    };
    final secondary = tone == ProfessorProfileButtonTone.secondary;
    final face = Container(
      height: height,
      width: double.infinity,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: ShapeDecoration(
        color: background,
        shape: const StadiumBorder(),
      ),
      child: loading
          ? SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(strokeWidth: 2.4, color: ink),
            )
          : FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 23, color: ink),
                    const SizedBox(width: 9),
                  ],
                  Text(
                    label,
                    maxLines: 1,
                    style: ProfessorProfileStyle.text(
                      secondary ? 15 : 16,
                      line: 20,
                      weight: secondary ? FontWeight.w700 : FontWeight.w800,
                      spacing: -0.2,
                      color: ink,
                    ),
                  ),
                ],
              ),
            ),
    );
    final onTap = loading ? null : onPressed;
    if (onTap == null) {
      return Semantics(
        container: true,
        button: true,
        enabled: false,
        label: label,
        excludeSemantics: true,
        child: face,
      );
    }
    return RankingPressable(semanticLabel: label, onTap: onTap, child: face);
  }
}
