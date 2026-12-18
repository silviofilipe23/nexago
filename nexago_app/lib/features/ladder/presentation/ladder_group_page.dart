import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/layout/nexa_content_width.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/ui/app_snackbar.dart';
import '../../../core/ui/app_status_views.dart';
import '../../../core/ui/nexa_async_view.dart';
import '../../../core/ui/nexa_card.dart';
import '../../prize_draw/presentation/widgets/prize_draw_header.dart';
import '../application/ladder_actions.dart';
import '../application/ladder_providers.dart';
import '../domain/ladder.dart';
import '../domain/ladder_calendar.dart';
import '../domain/ladder_group.dart';
import '../domain/ladder_group_logic.dart';
import '../domain/ladder_labels.dart';
import '../domain/ladder_standings.dart';
import 'widgets/ladder_contacts_sheet.dart';
import 'widgets/ladder_group_sections.dart';
import 'widgets/ladder_propose_sheet.dart';
import 'widgets/ladder_result_sheets.dart';
import 'widgets/ladder_score_sheet.dart';
import 'widgets/ladder_ui.dart';

/// `/ranking-escada/:ladderId/grupos/:groupId`: o grupo da rodada. Para quem
/// é do grupo: marcar a data, lançar e conferir o placar, desempatar e
/// chamar os colegas no WhatsApp. Para os outros, só leitura.
class LadderGroupPage extends ConsumerWidget {
  const LadderGroupPage({
    super.key,
    required this.ladderId,
    required this.groupId,
  });

  final String ladderId;
  final String groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (ladderId: ladderId, groupId: groupId);
    final groupAsync = ref.watch(ladderGroupProvider(key));
    final ladder = ref.watch(ladderProvider(ladderId)).valueOrNull;
    final group = groupAsync.valueOrNull;
    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            PrizeDrawHeader(
              title: group == null
                  ? 'Grupo'
                  : 'Grupo ${group.index} · Rodada ${group.round}',
              subtitle: ladder?.name ?? '',
              fallbackLocation: '/ranking-escada/$ladderId',
            ),
            Expanded(
              child: NexaAsyncView<LadderGroup?>(
                value: groupAsync,
                onRetry: () => ref.invalidate(ladderGroupProvider(key)),
                errorMessage: 'Não foi possível carregar o grupo.',
                emptyWhen: (g) => g == null,
                empty: const AppEmptyView(
                  icon: Icons.groups_outlined,
                  title: 'Grupo não encontrado',
                  subtitle: 'A rodada pode ter sido refeita pelo organizador.',
                ),
                data: (g) => ladder == null
                    ? const AppLoadingView()
                    : _GroupBody(ladder: ladder, group: g!),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GroupBody extends ConsumerStatefulWidget {
  const _GroupBody({required this.ladder, required this.group});

  final Ladder ladder;
  final LadderGroup group;

  @override
  ConsumerState<_GroupBody> createState() => _GroupBodyState();
}

class _GroupBodyState extends ConsumerState<_GroupBody> {
  bool _busy = false;

  String get _ladderId => widget.ladder.id;
  String get _groupId => widget.group.id;

  Future<void> _run(Future<LadderFeedback> Function(LadderActions) call) async {
    if (_busy) return;
    setState(() => _busy = true);
    final feedback = await call(ref.read(ladderActionsProvider));
    if (!mounted) return;
    setState(() => _busy = false);
    showAppSnackBar(context, feedback.message, isError: feedback.isError);
  }

  Future<void> _propose(LadderRoundWindow? window, DateTime now) async {
    final input =
        await showLadderProposeSheet(context, window: window, now: now);
    if (input == null || !mounted) return;
    await _run((a) => a.proposeDate(
          ladderId: _ladderId,
          groupId: _groupId,
          startsAt: input.startsAt,
          place: input.place,
        ));
  }

  Future<void> _report() async {
    final profile = widget.ladder.scoringProfile;
    if (profile == null) return;
    final games = await showLadderScoreSheet(
      context,
      group: widget.group,
      profile: profile,
    );
    if (games == null || !mounted) return;
    await _run((a) => a.reportResult(
          ladderId: _ladderId,
          groupId: _groupId,
          games: games,
        ));
  }

  Future<void> _contest() async {
    final reason = await showLadderContestSheet(context);
    if (reason == null || !mounted) return;
    await _run((a) => a.contestResult(
          ladderId: _ladderId,
          groupId: _groupId,
          reason: reason,
        ));
  }

  Future<void> _tiebreak(List<String> cluster) async {
    final order = await showLadderTiebreakSheet(
      context,
      group: widget.group,
      cluster: cluster,
    );
    if (order == null || !mounted) return;
    await _run((a) => a.reportTiebreak(
          ladderId: _ladderId,
          groupId: _groupId,
          order: order,
        ));
  }

  @override
  Widget build(BuildContext context) {
    final ladder = widget.ladder;
    final group = widget.group;
    final uid = ref.watch(ladderUidProvider);
    final now = ref.watch(ladderClockProvider)();
    final round = ref
        .watch(ladderRoundProvider((ladderId: ladder.id, round: group.round)))
        .valueOrNull;
    final window = round == null
        ? null
        : ladderRoundWindow(round.startDate, ladder.roundDurationDays);
    final isMember = group.includes(uid);
    final isCurrent = ladder.isRunning && ladder.currentRound == group.round;
    // O servidor recusa qualquer ação fora da rodada corrente.
    final canAct = isMember && isCurrent && !_busy;
    final step = isMember ? groupStepFor(group, uid, window, now) : null;
    final profile = ladder.scoringProfile;
    final cluster =
        canAct && profile != null ? myTieCluster(group, profile, uid) : null;

    return NexaReadableInset(
      builder: (context, inset) => ListView(
        padding: EdgeInsets.fromLTRB(20 + inset, 4, 20 + inset, 40),
        children: [
          if (step != null)
            _StepCard(
              group: group,
              step: step,
              window: window,
              actions: [
                if (canAct &&
                    group.fixed == null &&
                    canProposeDate(group, uid, window, now))
                  _Action(
                    'ladder-action-propose',
                    group.proposals.isEmpty
                        ? 'Propor data'
                        : 'Propor outra data',
                    Icons.event_rounded,
                    () => _propose(window, now),
                    primary: step == LadderGroupStep.proposeDate ||
                        step == LadderGroupStep.waitProposal,
                  ),
                if (canAct &&
                    canReportResult(group, uid, now) &&
                    ladder.scoringProfile != null)
                  _Action('ladder-action-report', 'Lançar placar',
                      Icons.scoreboard_outlined, _report),
                if (canAct && canContest(group, uid, now))
                  _Action('ladder-action-contest', 'Contestar placar',
                      Icons.flag_outlined, _contest,
                      primary: false),
                if (cluster != null)
                  _Action('ladder-action-tiebreak', 'Registrar desempate',
                      Icons.swap_vert_rounded, () => _tiebreak(cluster)),
                if (isMember && !group.isClosed)
                  _Action(
                    'ladder-action-contacts',
                    'Chamar no WhatsApp',
                    Icons.chat_outlined,
                    () => showLadderContactsSheet(
                      context,
                      ladderId: ladder.id,
                      group: group,
                      uid: uid,
                    ),
                    primary: false,
                  ),
              ],
            ),
          if (group.resultStatus == LadderResultStatus.contested &&
              group.contestReason.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            LadderSectionCard(
              title: 'Contestação',
              child: LadderNote(
                '${group.firstNameOf(group.contestedBy ?? '')}: '
                '“${group.contestReason}”',
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          LadderGroupAthletesSection(group: group, uid: uid),
          const SizedBox(height: AppSpacing.md),
          _ScheduleSection(
            group: group,
            uid: uid,
            window: window,
            now: now,
            canAct: canAct,
            onAnswer: (p, answer) => _run((a) => a.answerProposal(
                  ladderId: _ladderId,
                  groupId: _groupId,
                  proposalId: p.id,
                  answer: answer,
                )),
            onFix: (p) => _run((a) => a.fixDate(
                  ladderId: _ladderId,
                  groupId: _groupId,
                  proposalId: p.id,
                )),
          ),
          const SizedBox(height: AppSpacing.md),
          LadderGamesSection(group: group),
          const SizedBox(height: AppSpacing.md),
          LadderStandingsSection(
            group: group,
            profile: ladder.scoringProfile,
            uid: uid,
          ),
        ],
      ),
    );
  }
}

class _Action {
  const _Action(
    this.key,
    this.label,
    this.icon,
    this.onPressed, {
    this.primary = true,
  });

  final String key;
  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final bool primary;
}

/// O que fazer agora, com os botões da vez.
class _StepCard extends StatelessWidget {
  const _StepCard({
    required this.group,
    required this.step,
    required this.window,
    required this.actions,
  });

  final LadderGroup group;
  final LadderGroupStep step;
  final LadderRoundWindow? window;
  final List<_Action> actions;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final copy = groupStepCopy(step: step, group: group, window: window);
    return NexaCard(
      key: const Key('ladder-step-card'),
      side: BorderSide(color: colors.brand.withValues(alpha: 0.5)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'AGORA',
            style: AppTypography.eyebrow.copyWith(color: colors.brandText),
          ),
          const SizedBox(height: 4),
          Text(
            copy.title,
            style: AppTypography.titleM.copyWith(color: colors.onSurface),
          ),
          const SizedBox(height: 4),
          LadderNote(copy.detail),
          for (final action in actions) ...[
            const SizedBox(height: AppSpacing.sm),
            action.primary
                ? FilledButton.icon(
                    key: Key(action.key),
                    onPressed: action.onPressed,
                    icon: Icon(action.icon, size: 18),
                    label: Text(action.label),
                  )
                : OutlinedButton.icon(
                    key: Key(action.key),
                    onPressed: action.onPressed,
                    icon: Icon(action.icon, size: 18),
                    label: Text(action.label),
                  ),
          ],
        ],
      ),
    );
  }
}

/// A data do jogo: a fixada, ou as propostas com as respostas.
class _ScheduleSection extends StatelessWidget {
  const _ScheduleSection({
    required this.group,
    required this.uid,
    required this.window,
    required this.now,
    required this.canAct,
    required this.onAnswer,
    required this.onFix,
  });

  final LadderGroup group;
  final String uid;
  final LadderRoundWindow? window;
  final DateTime now;
  final bool canAct;
  final void Function(LadderProposal, LadderAnswer) onAnswer;
  final ValueChanged<LadderProposal> onFix;

  @override
  Widget build(BuildContext context) {
    final fixed = fixedProposalOf(group);
    final fixedBy = group.fixed?.by;
    if (fixed != null) {
      return LadderSectionCard(
        title: 'Jogo marcado',
        eyebrow: fixedBy == null ? null : fixedByLabel(fixedBy),
        child: LadderProposalTile(
          group: group,
          proposal: fixed,
          uid: uid,
          isFixed: true,
        ),
      );
    }
    final open = canAct && isSchedulingOpen(group);
    final fix = canAct && canFixDate(group, uid, window, now);
    return LadderSectionCard(
      title: 'Data do jogo',
      child: group.proposals.isEmpty
          ? LadderNote(group.hasWalkover || group.isClosed
              ? 'Nenhuma data foi proposta.'
              : 'Nenhuma proposta ainda.')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final p in group.proposals)
                  LadderProposalTile(
                    group: group,
                    proposal: p,
                    uid: uid,
                    onAnswer: open && p.by != uid
                        ? (answer) => onAnswer(p, answer)
                        : null,
                    onFix: fix ? () => onFix(p) : null,
                  ),
              ],
            ),
    );
  }
}
