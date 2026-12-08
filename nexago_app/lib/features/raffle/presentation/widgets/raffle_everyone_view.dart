import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../prize_draw/presentation/widgets/prize_draw_atoms.dart';
import '../../domain/raffle.dart';
import '../../domain/raffle_entry.dart';
import '../../domain/raffle_labels.dart';
import '../../domain/raffle_logic.dart';
import 'raffle_requirements_section.dart';

/// Modo "todo mundo" antes do sorteio: não tem "Participar". Explica que vale
/// para todos, diz se o atleta está concorrendo e mostra a checagem do
/// servidor (requisitos automáticos + app instalado).
class RaffleEveryoneView extends StatelessWidget {
  const RaffleEveryoneView({
    super.key,
    required this.raffle,
    required this.eligibility,
    required this.onAction,
  });

  final Raffle raffle;

  /// `null` enquanto a checagem carrega (ou se falhou).
  final RaffleEligibility? eligibility;
  final ValueChanged<RaffleRequirementAction> onAction;

  @override
  Widget build(BuildContext context) {
    final eligibility = this.eligibility;
    final loading = eligibility == null;
    final appCheck = eligibility?.appInstalledCheck;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PrizeNotice(
          key: Key('raffle-everyone-explanation'),
          icon: Icons.groups_rounded,
          text: raffleEveryoneExplanation,
        ),
        const SizedBox(height: 12),
        if (eligibility != null) ...[
          _StatusCard(
            raffle: raffle,
            eligibility: eligibility,
            onAction: onAction,
          ),
          const SizedBox(height: 14),
        ],
        const PrizeSectionLabel('Conferido pelo nexaGO'),
        const SizedBox(height: 6),
        for (final requirement in raffle.automaticRequirements)
          RaffleCheckRow(
            id: requirement.id,
            label: raffleRequirementLabel(requirement),
            note: raffleRequirementNote(requirement),
            check: eligibility?.checkFor(requirement.id),
            loading: loading,
            action: raffleRequirementAction(requirement.kind),
            onAction: onAction,
          ),
        // Servidor antigo pode não mandar o item: só aparece quando vem.
        if (loading || appCheck != null)
          RaffleCheckRow(
            id: raffleAppInstalledCheckId,
            label: raffleAppInstalledLabel,
            check: appCheck == null
                ? null
                : RaffleRequirementCheck(
                    requirementId: appCheck.requirementId,
                    met: appCheck.met,
                    progress: appCheck.met == false
                        ? raffleAppInstalledHint
                        : null,
                  ),
            loading: loading,
            action: RaffleRequirementAction.enableNotifications,
            onAction: onAction,
          ),
      ],
    );
  }
}

/// "Você está concorrendo" ou o que falta (inclusive cadastro não concluído).
class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.raffle,
    required this.eligibility,
    required this.onAction,
  });

  final Raffle raffle;
  final RaffleEligibility eligibility;
  final ValueChanged<RaffleRequirementAction> onAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final participating = eligibility.participating;
    final profileIncomplete = raffleEveryoneProfileIncomplete(eligibility);
    final missing = raffleEveryoneMissingCount(raffle, eligibility);
    final drawAt = raffle.drawAt;
    final resultLine = drawAt == null
        ? ''
        : ' O resultado sai ${raffleDateTimeLabel(drawAt)}.';
    final detail = participating
        ? 'Você concorre com 1 chance, sem precisar fazer nada.$resultLine'
        : profileIncomplete
        ? 'Conclua seu cadastro no nexaGO para concorrer.'
        : missing > 0
        ? '${raffleMissingLabel(missing)} para concorrer.'
        : 'Confira os requisitos abaixo.';
    final tone = participating ? colors.win : colors.pending;
    return PrizeCard(
      key: Key(
        participating ? 'raffle-everyone-in' : 'raffle-everyone-missing',
      ),
      highlight: participating,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                participating
                    ? Icons.check_circle_rounded
                    : Icons.error_outline_rounded,
                size: 18,
                color: tone,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  participating
                      ? 'Você está concorrendo'
                      : 'Você ainda não está concorrendo',
                  style: AppTypography.soraRegular(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            detail,
            style: AppTypography.bodyS.copyWith(
              color: colors.onSurfaceMuted,
              height: 1.4,
            ),
          ),
          if (profileIncomplete)
            TextButton(
              key: const Key('raffle-everyone-complete-profile'),
              onPressed: () =>
                  onAction(RaffleRequirementAction.completeProfile),
              style: TextButton.styleFrom(
                foregroundColor: colors.brandText,
                padding: const EdgeInsets.symmetric(horizontal: 4),
              ),
              child: const Text('Completar cadastro'),
            ),
        ],
      ),
    );
  }
}
