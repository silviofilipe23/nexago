import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import 'voting_page_parts.dart';

/// A5 · conta nova: o voto está guardado e só entra com o celular
/// confirmado por SMS (RD1). O botão reabre a confirmação e vota de novo.
class VotingPendingPhoneView extends StatelessWidget {
  const VotingPendingPhoneView({
    super.key,
    required this.candidateName,
    this.candidatePhotoUrl,
    required this.busy,
    required this.notice,
    required this.onConfirmPhone,
  });

  final String candidateName;
  final String? candidatePhotoUrl;
  final bool busy;
  final String? notice;
  final VoidCallback onConfirmPhone;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final notice = this.notice;
    return VotingScrollWithFooter(
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (notice != null) VotingNotice(notice),
          VotingPrimaryButton(
            label: 'Confirmar celular',
            onPressed: busy ? null : onConfirmPhone,
          ),
        ],
      ),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            color:
                AppColors.brand.withValues(alpha: colors.isDark ? 0.14 : 0.08),
            border: Border.all(color: AppColors.brand.withValues(alpha: 0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const VotingIconBadge(
                icon: Icons.smartphone_rounded,
                color: AppColors.brand,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Falta um passo para votar',
                style: AppTypography.titleM.copyWith(color: colors.onSurface),
              ),
              const SizedBox(height: AppSpacing.sm),
              const VotingBoldSentence(
                before: 'Contas criadas depois que a votação abriu confirmam '
                    'o celular por SMS. É o que mantém a votação justa: ',
                bold: 'um voto por celular',
                after: '.',
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        VotingVoteCard(
          name: candidateName,
          photoUrl: candidatePhotoUrl,
          icon: Icons.hourglass_bottom_rounded,
          color: colors.pending,
          title: 'Voto guardado',
          body: VotingBoldSentence(
            before: 'Seu voto em ',
            bold: candidateName,
            after: ' está guardado e entra assim que o celular for '
                'confirmado.',
          ),
        ),
      ],
    );
  }
}
