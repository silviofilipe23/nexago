import 'package:flutter/material.dart';

import '../../../../core/sports/scoring_profile.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/ladder_group.dart';
import '../../domain/ladder_group_logic.dart';
import '../../domain/ladder_labels.dart';
import '../../domain/ladder_score_draft.dart';
import '../../domain/ladder_standings.dart';
import 'ladder_ui.dart';

/// Os atletas do grupo na ordem da rodada (p1…p4/p5), com quem marca o
/// jogo, o 1º do grupo e os W.O.
class LadderGroupAthletesSection extends StatelessWidget {
  const LadderGroupAthletesSection({
    super.key,
    required this.group,
    required this.uid,
  });

  final LadderGroup group;
  final String uid;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final first = firstOfGroup(group);
    return LadderSectionCard(
      title: 'Atletas',
      child: Column(
        children: [
          for (var i = 0; i < group.athletes.length; i++)
            Builder(builder: (context) {
              final a = group.athletes[i];
              final wo = group.walkovers[a.uid];
              final tags = [
                if (a.category.isNotEmpty) 'Cat. ${a.category}',
                if (a.uid == group.responsibleId) 'marca o jogo',
                if (a.uid == first && !group.isClosed) '1º do grupo',
                if (wo != null) 'W.O.: ${walkoverReasonLabel(wo)}',
              ].join(' · ');
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Row(
                  children: [
                    SizedBox(
                      width: 30,
                      child: Text(
                        'p${i + 1}',
                        style: AppTypography.monoMeta
                            .copyWith(color: colors.onSurfaceMuted),
                      ),
                    ),
                    LadderAvatar(name: a.name, photoUrl: a.photoUrl, size: 34),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            a.uid == uid ? '${a.name} (você)' : a.name,
                            style: AppTypography.titleS
                                .copyWith(color: colors.onSurface),
                          ),
                          if (tags.isNotEmpty)
                            Text(
                              tags,
                              style: AppTypography.bodyS.copyWith(
                                color: wo == null
                                    ? colors.onSurfaceMuted
                                    : colors.live,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

/// Uma proposta de data: quando, onde, quem propôs e as respostas. As
/// ações chegam prontas da página (`null` = botão escondido).
class LadderProposalTile extends StatelessWidget {
  const LadderProposalTile({
    super.key,
    required this.group,
    required this.proposal,
    required this.uid,
    this.isFixed = false,
    this.onAnswer,
    this.onFix,
  });

  final LadderGroup group;
  final LadderProposal proposal;
  final String uid;
  final bool isFixed;
  final ValueChanged<LadderAnswer>? onAnswer;
  final VoidCallback? onFix;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final startsAt = proposal.startsAt;
    final mine = proposal.answerOf(uid);
    final answers = [
      for (final id in group.athleteIds)
        '${group.firstNameOf(id)} ${switch (proposal.answerOf(id)) {
          LadderAnswer.yes => '✓',
          LadderAnswer.no => '✗',
          null => '…',
        }}',
    ].join('  ');
    return Container(
      key: Key('ladder-proposal-${proposal.id}'),
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color:
            isFixed ? colors.win.withValues(alpha: 0.12) : colors.surfaceRaised,
        borderRadius: AppRadii.mdAll,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            startsAt == null ? 'Data inválida' : ladderDateTimeLabel(startsAt),
            style: AppTypography.titleS.copyWith(color: colors.onSurface),
          ),
          if (proposal.place.isNotEmpty)
            Text(
              proposal.place,
              style: AppTypography.bodyM.copyWith(color: colors.onSurface),
            ),
          const SizedBox(height: 2),
          LadderNote('Proposta de ${group.firstNameOf(proposal.by)} · '
              '${yesCount(group, proposal)}/${group.athleteIds.length} sim'),
          const SizedBox(height: 4),
          Text(
            answers,
            style:
                AppTypography.monoMeta.copyWith(color: colors.onSurfaceMuted),
          ),
          if (onAnswer != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: _AnswerButton(
                    key: Key('ladder-answer-yes-${proposal.id}'),
                    label: 'Posso',
                    selected: mine == LadderAnswer.yes,
                    onPressed: () => onAnswer!(LadderAnswer.yes),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _AnswerButton(
                    key: Key('ladder-answer-no-${proposal.id}'),
                    label: 'Não posso',
                    selected: mine == LadderAnswer.no,
                    onPressed: () => onAnswer!(LadderAnswer.no),
                  ),
                ),
              ],
            ),
          ],
          if (onFix != null) ...[
            const SizedBox(height: AppSpacing.sm),
            FilledButton.tonal(
              key: Key('ladder-fix-${proposal.id}'),
              onPressed: onFix,
              child: const Text('Fixar esta data'),
            ),
          ],
        ],
      ),
    );
  }
}

class _AnswerButton extends StatelessWidget {
  const _AnswerButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => selected
      ? FilledButton(onPressed: onPressed, child: Text(label))
      : OutlinedButton(onPressed: onPressed, child: Text(label));
}

/// Os jogos do rodízio com o placar lançado.
class LadderGamesSection extends StatelessWidget {
  const LadderGamesSection({super.key, required this.group});

  final LadderGroup group;

  String _side(List<String> side) => side.map(group.firstNameOf).join(' e ');

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return LadderSectionCard(
      title: 'Jogos do rodízio',
      child: Column(
        children: [
          for (var i = 0; i < group.games.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Row(
                children: [
                  SizedBox(
                    width: 30,
                    child: Text(
                      'J${i + 1}',
                      style: AppTypography.monoMeta
                          .copyWith(color: colors.onSurfaceMuted),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_side(group.games[i].sideA)} × '
                          '${_side(group.games[i].sideB)}',
                          style: AppTypography.bodyM
                              .copyWith(color: colors.onSurface),
                        ),
                        if (group.games[i].sitsOut != null)
                          LadderNote(
                            '${group.firstNameOf(group.games[i].sitsOut!)} '
                            'folga',
                          ),
                      ],
                    ),
                  ),
                  Text(
                    gameScoreText(group.games[i]),
                    style:
                        AppTypography.labelL.copyWith(color: colors.onSurface),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Classificação do grupo (prévia enquanto a rodada corre; a final depois
/// do fechamento) com o movimento de cada um.
class LadderStandingsSection extends StatelessWidget {
  const LadderStandingsSection({
    super.key,
    required this.group,
    required this.profile,
    required this.uid,
  });

  final LadderGroup group;
  final ScoringProfile? profile;
  final String uid;

  String _note(LadderStandingsPreview preview) => switch (preview.source) {
        LadderStandingSource.finalResult => 'Classificação final da rodada.',
        LadderStandingSource.manual => 'Ordem definida pelo organizador.',
        LadderStandingSource.walkover =>
          'Grupo com W.O.: quem levou desce 2 grupos, os outros ficam.',
        LadderStandingSource.notPlayed =>
          'Sem placar ainda. Se o grupo não jogar, ninguém se mexe.',
        LadderStandingSource.computed =>
          group.resultStatus == LadderResultStatus.confirmed
              ? 'Vitórias, depois saldo de games. Vale no fechamento.'
              : 'Prévia pelo placar lançado: vitórias, depois saldo de games.',
      };

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final preview = standingsPreview(group, profile);
    final showStats = preview.source == LadderStandingSource.computed ||
        preview.source == LadderStandingSource.manual;
    return LadderSectionCard(
      title: 'Classificação',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final row in preview.rows)
            Padding(
              key: Key('ladder-standing-${row.uid}'),
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Row(
                children: [
                  SizedBox(
                    width: 30,
                    child: Text(
                      '${row.place}º',
                      style: AppTypography.labelL.copyWith(
                        color: row.uid == uid
                            ? colors.brandText
                            : colors.onSurface,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      row.uid == uid
                          ? '${group.nameOf(row.uid)} (você)'
                          : group.nameOf(row.uid),
                      style:
                          AppTypography.bodyM.copyWith(color: colors.onSurface),
                    ),
                  ),
                  if (showStats)
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.sm),
                      child: Text(
                        '${row.wins}V · ${row.balance >= 0 ? '+' : ''}'
                        '${row.balance}',
                        style: AppTypography.monoMeta
                            .copyWith(color: colors.onSurfaceMuted),
                      ),
                    ),
                  LadderMovePill.delta(row.delta, walkover: row.walkover),
                ],
              ),
            ),
          const SizedBox(height: 4),
          LadderNote(_note(preview)),
          if (preview.unresolvedTies.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Empate entre ${preview.unresolvedTies.map((c) => c.map(group.firstNameOf).join(', ')).join(' e ')}: '
              'registrem o desempate ou vale a ordem de início do grupo.',
              style: AppTypography.bodyS.copyWith(color: colors.pending),
            ),
          ],
        ],
      ),
    );
  }
}
