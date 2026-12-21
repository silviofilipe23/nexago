import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/tournament_voting.dart';
import '../../domain/tournament_voting_logic.dart';
import '../../domain/tournament_voting_page_logic.dart';
import 'tournament_voting_card_parts.dart';
import 'voting_page_parts.dart';

/// Busca + lista de candidatos para escolher (A2 com %, A4 sem %).
/// Você e o parceiro aparecem no fim, sem toque.
class VotingCandidateList extends StatefulWidget {
  const VotingCandidateList({
    super.key,
    required this.standings,
    required this.viewerUid,
    required this.showPct,
    required this.chosenUid,
    required this.onChoose,
    this.currentVoteUid,
  });

  final VotingStandings standings;
  final String viewerUid;
  final bool showPct;
  final String? chosenUid;
  final ValueChanged<String> onChoose;

  /// Marca "Seu voto" nesse candidato (A4).
  final String? currentVoteUid;

  @override
  State<VotingCandidateList> createState() => _VotingCandidateListState();
}

class _VotingCandidateListState extends State<VotingCandidateList> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final s = widget.standings;
    final total = s.candidateCount > 0 ? s.candidateCount : s.candidates.length;
    final rows = votingCandidateRows(
      standings: s,
      viewerUid: widget.viewerUid,
      query: _query,
      showPct: widget.showPct,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          onChanged: (value) => setState(() => _query = value),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Buscar entre os $total atletas',
            prefixIcon: const Icon(Icons.search_rounded),
            isDense: true,
            filled: true,
            fillColor: colors.surfaceCard,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (rows.isEmpty)
          Text('Nenhum atleta com esse nome.', style: votingMutedStyle(context))
        else
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: row.enabled
                  ? _CandidateTile(
                      row: row,
                      selected: row.uid == widget.chosenUid,
                      isCurrentVote: row.uid == widget.currentVoteUid,
                      onTap: () => widget.onChoose(row.uid),
                    )
                  : _BlockedCandidateTile(row: row),
            ),
      ],
    );
  }
}

class _CandidateTile extends StatelessWidget {
  const _CandidateTile({
    required this.row,
    required this.selected,
    required this.isCurrentVote,
    required this.onTap,
  });

  final VotingCandidateRow row;
  final bool selected;
  final bool isCurrentVote;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final c = row.candidate;
    final pct = row.pct;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected
            ? AppColors.brand.withValues(alpha: 0.1)
            : colors.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected
                ? AppColors.brand
                : colors.onSurface.withValues(alpha: 0.08),
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 20,
                  color: selected ? AppColors.brand : colors.onSurfaceMuted,
                ),
                const SizedBox(width: AppSpacing.sm),
                VotingAvatar(candidate: c),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: _CandidateInfo(candidate: c, pct: pct)),
                if (pct != null) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    '$pct%',
                    style: AppTypography.mono(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: colors.onSurface,
                    ),
                  ),
                ],
                if (isCurrentVote) ...[
                  const SizedBox(width: AppSpacing.sm),
                  const VotingTag(label: 'Seu voto', tone: VotingTagTone.open),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CandidateInfo extends StatelessWidget {
  const _CandidateInfo({required this.candidate, required this.pct});

  final VotingCandidate candidate;
  final int? pct;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final pct = this.pct;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          candidate.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.labelL.copyWith(
            color: colors.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (candidate.teamLabel.isNotEmpty)
          Text(
            candidate.teamLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.bodyS.copyWith(color: colors.onSurfaceMuted),
          ),
        if (pct != null) ...[
          const SizedBox(height: AppSpacing.xs),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: pct.clamp(0, 100) / 100,
              minHeight: 5,
              color: AppColors.brand,
              backgroundColor: colors.onSurface.withValues(alpha: 0.08),
            ),
          ),
        ],
      ],
    );
  }
}

/// Você ou o parceiro: visível, mas sem toque.
class _BlockedCandidateTile extends StatelessWidget {
  const _BlockedCandidateTile({required this.row});

  final VotingCandidateRow row;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final self = row.state == CandidateRowState.self;
    return Opacity(
      opacity: 0.6,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colors.onSurface.withValues(alpha: 0.08)),
        ),
        child: Row(
          children: [
            VotingAvatar(candidate: row.candidate, muted: true),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${row.candidate.name} · '
                    '${self ? 'você' : 'seu parceiro'}',
                    style: AppTypography.labelL.copyWith(
                      color: colors.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    self
                        ? 'Não dá para votar em si mesmo'
                        : 'Não dá para votar no parceiro',
                    style: AppTypography.bodyS.copyWith(
                      color: colors.onSurfaceMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Erro, botão de confirmar e a letra miúda (rodapé de A2/A4).
class VotingConfirmFooter extends StatelessWidget {
  const VotingConfirmFooter({
    super.key,
    required this.action,
    required this.busy,
    required this.error,
    required this.finePrint,
    required this.onConfirm,
  });

  final VotingConfirmAction action;
  final bool busy;
  final String? error;
  final String finePrint;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final error = this.error;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null) VotingNotice(error),
        if (action.keepsCurrentVote)
          VotingGhostButton(label: action.label, onPressed: null)
        else
          VotingPrimaryButton(
            label: action.label,
            onPressed: action.enabled && !busy ? onConfirm : null,
          ),
        const SizedBox(height: AppSpacing.sm),
        VotingFinePrint(finePrint),
      ],
    );
  }
}
