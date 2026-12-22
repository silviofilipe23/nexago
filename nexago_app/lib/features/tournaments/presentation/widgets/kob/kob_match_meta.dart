import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_radii.dart';
import 'package:nexago_app/core/theme/app_spacing.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';

import '../../../domain/tournament_match.dart';
import '../../../domain/tournament_match_display.dart';

/// Horário e quadra de um jogo numa linha só: "14:30 · Quadra 2".
String kobMatchMeta(TournamentMatch match) {
  return [
    matchTimeLabelForCard(match),
    matchCourtLabelForCard(match),
  ].where((part) => part.trim().isNotEmpty).join(' · ');
}

/// Selo de estado de um jogo.
class KobMatchStatusChip extends StatelessWidget {
  const KobMatchStatusChip({super.key, required this.match});

  final TournamentMatch match;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final (label, tone) = match.isInProgress
        ? ('AO VIVO', AppColors.live)
        : match.isCompleted
            ? ('ENCERRADO', colors.onSurfaceMuted)
            : ('', colors.onSurfaceMuted);
    if (label.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.12),
        borderRadius: AppRadii.smAll,
      ),
      child: Text(
        label,
        style: AppTypography.eyebrow.copyWith(color: colors.readableTone(tone)),
      ),
    );
  }
}
