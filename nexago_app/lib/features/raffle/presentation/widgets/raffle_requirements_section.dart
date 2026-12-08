import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../prize_draw/presentation/widgets/prize_draw_atoms.dart';
import '../../domain/raffle.dart';
import '../../domain/raffle_entry.dart';
import '../../domain/raffle_labels.dart';
import '../../domain/raffle_logic.dart';

/// O que a tela faz quando o atleta toca nos botões dos requisitos.
class RaffleRequirementCallbacks {
  const RaffleRequirementCallbacks({
    required this.onToggleDeclared,
    required this.onOpenLink,
    required this.onAction,
    required this.onInstagramEdited,
  });

  final ValueChanged<String> onToggleDeclared;
  final ValueChanged<RaffleRequirement> onOpenLink;
  final ValueChanged<RaffleRequirementAction> onAction;
  final VoidCallback onInstagramEdited;
}

/// Tela A1: o que o nexaGO já conferiu (automáticos) e o que o atleta
/// confirma (declarados), com o @ do Instagram quando algum pede.
class RaffleRequirementsSection extends StatelessWidget {
  const RaffleRequirementsSection({
    super.key,
    required this.raffle,
    required this.eligibility,
    required this.declared,
    required this.instagramController,
    required this.callbacks,
  });

  final Raffle raffle;

  /// `null` enquanto a checagem carrega.
  final RaffleEligibility? eligibility;
  final Set<String> declared;
  final TextEditingController instagramController;
  final RaffleRequirementCallbacks callbacks;

  @override
  Widget build(BuildContext context) {
    final automatic = raffle.automaticRequirements;
    final declaredReqs = raffle.declaredRequirements;
    if (automatic.isEmpty && declaredReqs.isEmpty) {
      return const PrizeNotice(
        icon: Icons.check_circle_outline_rounded,
        text: 'Este sorteio não tem requisitos: é só participar.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (automatic.isNotEmpty) ...[
          const PrizeSectionLabel('Conferido pelo nexaGO'),
          const SizedBox(height: 6),
          for (final requirement in automatic)
            _AutomaticRow(
              requirement: requirement,
              check: eligibility?.checkFor(requirement.id),
              loading: eligibility == null,
              onAction: callbacks.onAction,
            ),
          const SizedBox(height: 14),
        ],
        if (declaredReqs.isNotEmpty) ...[
          const PrizeSectionLabel('Você confirma'),
          const SizedBox(height: 6),
          for (final requirement in declaredReqs)
            _DeclaredRow(
              requirement: requirement,
              declared: declared.contains(requirement.id),
              onToggle: () => callbacks.onToggleDeclared(requirement.id),
              onOpenLink: raffleInstagramLink(requirement) == null
                  ? null
                  : () => callbacks.onOpenLink(requirement),
            ),
        ],
        if (raffle.needsInstagram) ...[
          const SizedBox(height: 10),
          _InstagramField(
            controller: instagramController,
            onEdited: callbacks.onInstagramEdited,
          ),
        ],
        if (declaredReqs.isNotEmpty) ...[
          const SizedBox(height: 14),
          const PrizeNotice(
            icon: Icons.info_outline_rounded,
            text:
                'A equipe nexaGO confere o que você confirmou na hora da '
                'entrega. Se não estiver cumprido, o prêmio vai para o '
                'suplente.',
          ),
        ],
      ],
    );
  }
}

String _actionLabel(RaffleRequirementAction action) => switch (action) {
  RaffleRequirementAction.completeProfile => 'Completar cadastro',
  RaffleRequirementAction.editProfile => 'Editar perfil',
  RaffleRequirementAction.findTournaments => 'Ver torneios',
  RaffleRequirementAction.bookCourt => 'Reservar quadra',
  RaffleRequirementAction.enableNotifications => 'Ativar notificações',
  RaffleRequirementAction.none => '',
};

/// Um requisito automático do doc com o resultado da checagem.
class _AutomaticRow extends StatelessWidget {
  const _AutomaticRow({
    required this.requirement,
    required this.check,
    required this.loading,
    required this.onAction,
  });

  final RaffleRequirement requirement;
  final RaffleRequirementCheck? check;
  final bool loading;
  final ValueChanged<RaffleRequirementAction> onAction;

  @override
  Widget build(BuildContext context) => RaffleCheckRow(
    id: requirement.id,
    label: raffleRequirementLabel(requirement),
    note: raffleRequirementNote(requirement),
    check: check,
    loading: loading,
    action: raffleRequirementAction(requirement.kind),
    onAction: onAction,
  );
}

/// Linha de checagem: bolinha (carregando, cumprido ou não), rótulo,
/// observação e, quando não cumprido, o progresso/dica e o atalho.
class RaffleCheckRow extends StatelessWidget {
  const RaffleCheckRow({
    super.key,
    required this.id,
    required this.label,
    required this.check,
    required this.loading,
    required this.action,
    required this.onAction,
    this.note,
  });

  /// Id do requisito (ou `app_installed`), para as chaves dos testes.
  final String id;
  final String label;
  final String? note;
  final RaffleRequirementCheck? check;
  final bool loading;
  final RaffleRequirementAction action;
  final ValueChanged<RaffleRequirementAction> onAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final met = check?.met;
    final progress = check?.progress;
    final note = this.note;
    return Padding(
      key: ValueKey('raffle-auto-$id'),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _StatusDot(loading: loading, met: met == true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTypography.soraRegular(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface,
                  ),
                ),
                if (note != null)
                  Text(
                    note,
                    style: AppTypography.bodyS.copyWith(
                      color: colors.onSurfaceMuted,
                    ),
                  ),
                if (met == false && progress != null)
                  Text(
                    progress,
                    style: AppTypography.bodyS.copyWith(color: colors.pending),
                  ),
                if (met == false && action != RaffleRequirementAction.none)
                  TextButton(
                    key: ValueKey('raffle-action-$id'),
                    onPressed: () => onAction(action),
                    style: TextButton.styleFrom(
                      foregroundColor: colors.brandText,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                    ),
                    child: Text(_actionLabel(action)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.loading, required this.met});

  final bool loading;
  final bool met;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    if (loading) {
      return const SizedBox(
        width: 22,
        height: 22,
        child: Padding(
          padding: EdgeInsets.all(3),
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    final color = met ? colors.win : colors.pending;
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.16),
        border: Border.all(color: color),
      ),
      child: Icon(
        met ? Icons.check_rounded : Icons.close_rounded,
        size: 14,
        color: color,
        semanticLabel: met ? 'Cumprido' : 'Não cumprido',
      ),
    );
  }
}

class _DeclaredRow extends StatelessWidget {
  const _DeclaredRow({
    required this.requirement,
    required this.declared,
    required this.onToggle,
    this.onOpenLink,
  });

  final RaffleRequirement requirement;
  final bool declared;
  final VoidCallback onToggle;
  final VoidCallback? onOpenLink;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final note = raffleRequirementNote(requirement);
    final linkLabel = requirement.kind == RaffleRequirementKind.comment
        ? 'Abrir post'
        : 'Abrir Instagram';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(
            key: ValueKey('raffle-declare-${requirement.id}'),
            value: declared,
            onChanged: (_) => onToggle(),
            activeColor: AppColors.brand,
            visualDensity: VisualDensity.compact,
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GestureDetector(
                    onTap: onToggle,
                    child: Text(
                      raffleRequirementLabel(requirement),
                      style: AppTypography.soraRegular(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                  if (note != null)
                    Text(
                      note,
                      style: AppTypography.bodyS.copyWith(
                        color: colors.onSurfaceMuted,
                      ),
                    ),
                  if (onOpenLink != null)
                    TextButton.icon(
                      key: ValueKey('raffle-open-${requirement.id}'),
                      onPressed: onOpenLink,
                      style: TextButton.styleFrom(
                        foregroundColor: colors.brandText,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                      ),
                      icon: const Icon(Icons.open_in_new_rounded, size: 16),
                      label: Text(linkLabel),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InstagramField extends StatelessWidget {
  const _InstagramField({required this.controller, required this.onEdited});

  final TextEditingController controller;
  final VoidCallback onEdited;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const PrizeSectionLabel('Seu @ no Instagram'),
        const SizedBox(height: 6),
        TextField(
          key: const Key('raffle-instagram-field'),
          controller: controller,
          onChanged: (_) => onEdited(),
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(hintText: '@seuperfil'),
        ),
        const SizedBox(height: 6),
        Text(
          'Aparece só para a equipe nexaGO conferir. Fica salvo para os '
          'próximos sorteios.',
          style: AppTypography.bodyS.copyWith(color: colors.onSurfaceMuted),
        ),
      ],
    );
  }
}
