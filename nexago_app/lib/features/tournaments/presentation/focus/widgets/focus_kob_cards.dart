import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/focus/focus_campaign_ended.dart';
import '../../../domain/kob/kob_athlete_focus.dart';
import '../../../domain/kob/kob_athletes.dart';
import '../../../domain/kob/kob_focus_texts.dart';
import '../../../domain/kob/kob_words.dart';
import 'focus_quiet_pass.dart';

/// O herói do "Agora" no Rei/Rainha da Praia quando não há jogo do atleta pela
/// frente: esperando a fase, na final escolhendo o parceiro, fora do corte ou
/// no pódio. O card de campanha é do ATLETA, não de uma dupla.
class FocusKobHero extends StatelessWidget {
  const FocusKobHero({
    super.key,
    required this.focus,
    required this.athletes,
    required this.words,
    required this.campaign,
  });

  final KobAthleteFocus focus;
  final KobAthletes athletes;
  final KobWords words;

  /// Vitórias e derrotas na categoria; a colocação vem de [focus].
  final FocusCampaignSummary campaign;

  @override
  Widget build(BuildContext context) {
    final message = kobFocusMessage(focus, athletes, words);
    if (message == null) return const SizedBox.shrink();

    final standing = focus.standing;
    final isChampion = focus.status == KobCampaignStatus.champion;
    return FocusQuietPass(
      title: message.title,
      accent: isChampion,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FocusPassText(message.body),
          if (campaign.wins + campaign.losses > 0) ...[
            const SizedBox(height: AppSpacing.xl),
            FocusCampaignStats(
              title: 'SUA CAMPANHA',
              rankCaption: standing?.hasManyGroups ?? false
                  ? 'NO GRUPO'
                  : 'NA FASE',
              campaign: FocusCampaignSummary(
                wins: campaign.wins,
                losses: campaign.losses,
                groupRank: standing != null && standing.started
                    ? standing.place
                    : null,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// "Onde você está" enquanto há jogo pela frente: a colocação na tabela
/// individual, quem passa e quando o atleta folga.
class FocusKobStandingCard extends StatelessWidget {
  const FocusKobStandingCard({super.key, required this.lines});

  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.surfaceSheet,
          borderRadius: AppRadii.xlAll,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.screenH),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, line) in lines.indexed) ...[
                if (index > 0) const SizedBox(height: AppSpacing.sm),
                Text(
                  line,
                  style: AppTypography.bodyM.copyWith(
                    color: index == 0
                        ? AppColors.onSurface
                        : AppColors.onSurfaceMuted,
                    fontWeight: index == 0 ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
