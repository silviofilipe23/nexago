import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/focus/focus_campaign_ended.dart';

/// Casca glass do herói — mesma linguagem dos cards Arena / Grupo / rail.
class FocusGlassShell extends StatelessWidget {
  const FocusGlassShell({super.key, required this.child});

  final Widget child;

  static const _radius = 20.0;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(_radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(_radius),
            border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// V / D / colocação da campanha, no card glass do herói.
class FocusCampaignGlassCard extends StatelessWidget {
  const FocusCampaignGlassCard({
    super.key,
    required this.campaign,
    this.title = 'NOSSA CAMPANHA',
    this.rankCaption = 'NO GRUPO',
  });

  final FocusCampaignSummary campaign;
  final String title;

  /// Legenda da colocação, quando ela existe.
  final String rankCaption;

  @override
  Widget build(BuildContext context) {
    const radius = 20.0;
    final rank = campaign.groupRank;

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTypography.eyebrow.copyWith(
                  color: Colors.white.withValues(alpha: 0.55),
                  letterSpacing: 1.1,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: _CampaignStat(
                      icon: Icons.emoji_events_outlined,
                      iconColor: AppColors.win,
                      value: '${campaign.wins}',
                      label: campaign.wins == 1 ? 'VITÓRIA' : 'VITÓRIAS',
                    ),
                  ),
                  _CampaignDivider(),
                  Expanded(
                    child: _CampaignStat(
                      icon: Icons.close_rounded,
                      iconColor: AppColors.live,
                      value: '${campaign.losses}',
                      label: campaign.losses == 1 ? 'DERROTA' : 'DERROTAS',
                    ),
                  ),
                  if (rank != null) ...[
                    _CampaignDivider(),
                    Expanded(
                      child: _CampaignStat(
                        icon: Icons.bar_chart_rounded,
                        iconColor: Colors.white.withValues(alpha: 0.85),
                        value: focusCampaignRankLabel(rank),
                        label: rankCaption,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CampaignDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 44,
      color: Colors.white.withValues(alpha: 0.10),
    );
  }
}

class _CampaignStat extends StatelessWidget {
  const _CampaignStat({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, size: 18, color: iconColor),
        const SizedBox(height: 6),
        Text(
          value,
          style: AppTypography.monoStat.copyWith(
            color: Colors.white,
            fontSize: 28,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: AppTypography.eyebrow.copyWith(
            color: Colors.white.withValues(alpha: 0.7),
            fontSize: 10,
            letterSpacing: 0.6,
          ),
        ),
      ],
    );
  }
}
