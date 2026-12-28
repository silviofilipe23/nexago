import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import 'club_session_palette.dart';

/// Aviso no alto da folha quando a arena cancela a sessão.
class ClubSessionCanceledBanner extends StatelessWidget {
  const ClubSessionCanceledBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = ClubSessionPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.live.withValues(alpha: 0.12),
        borderRadius: AppRadii.xlAll,
        border: Border.all(color: AppColors.live.withValues(alpha: 0.4)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: [
            Icon(Icons.event_busy_rounded, color: palette.live, size: 20),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                'Sessão cancelada pela arena. Pagamentos confirmados são '
                'estornados automaticamente.',
                style: AppTypography.soraRegular(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                  color: palette.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
