import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/layout/nexa_content_width.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/ui/app_status_views.dart';
import '../../../core/ui/nexa_async_view.dart';
import '../../prize_draw/presentation/widgets/prize_draw_header.dart';
import '../application/ladder_providers.dart';
import '../domain/ladder.dart';
import '../domain/ladder_calendar.dart';
import '../domain/ladder_labels.dart';
import '../domain/ladder_ranking.dart';
import 'widgets/ladder_league_cards.dart';
import 'widgets/ladder_my_group_card.dart';
import 'widgets/ladder_ranking_section.dart';
import 'widgets/ladder_ui.dart';

/// `/ranking-escada/:ladderId`: meu grupo da rodada, os prazos, minha
/// campanha e a lista da divisão com filtro de categoria.
class LadderPage extends ConsumerWidget {
  const LadderPage({super.key, required this.ladderId});

  final String ladderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ladderAsync = ref.watch(ladderProvider(ladderId));
    final name = ladderAsync.valueOrNull?.name ?? 'Ranking Escada';
    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            PrizeDrawHeader(
              title: name,
              subtitle: _subtitle(ladderAsync.valueOrNull),
              fallbackLocation: AppRoutes.ladders,
            ),
            Expanded(
              child: NexaAsyncView<Ladder?>(
                value: ladderAsync,
                onRetry: () => ref.invalidate(ladderProvider(ladderId)),
                errorMessage: 'Não foi possível carregar o ranking.',
                emptyWhen: (l) => l == null,
                empty: const AppEmptyView(
                  icon: Icons.stairs_outlined,
                  title: 'Ranking não encontrado',
                  subtitle: 'Ele pode ter sido cancelado pelo organizador.',
                ),
                data: (ladder) => _LadderBody(ladder: ladder!),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _subtitle(Ladder? ladder) {
    if (ladder == null) return '';
    final round =
        ladder.currentRound > 0 ? 'Rodada ${ladder.currentRound} · ' : '';
    final city = ladder.city == null ? '' : '${ladder.city} · ';
    return '${ladderSportLabel(ladder.sport)} · $city$round'
        '${ladderStatusLabel(ladder.status)}';
  }
}

class _LadderBody extends ConsumerStatefulWidget {
  const _LadderBody({required this.ladder});

  final Ladder ladder;

  @override
  ConsumerState<_LadderBody> createState() => _LadderBodyState();
}

class _LadderBodyState extends ConsumerState<_LadderBody> {
  String? _divisionId;
  String? _category;

  @override
  Widget build(BuildContext context) {
    final ladder = widget.ladder;
    final uid = ref.watch(ladderUidProvider);
    final now = ref.watch(ladderClockProvider)();
    final entryAsync = ref.watch(myLadderEntryProvider(ladder.id));
    final entry = entryAsync.valueOrNull;
    // Só oferece a entrada com a ficha já lida: nunca pisca para quem joga.
    final canJoin = uid.isNotEmpty &&
        entryAsync.hasValue &&
        entry == null &&
        ladder.acceptsNewcomers &&
        (ladder.isRunning || ladder.status == LadderStatus.draft);
    final myGroups =
        ref.watch(myLadderGroupsProvider(ladder.id)).valueOrNull ?? const [];
    final current =
        ladder.isRunning ? currentGroupOf(myGroups, ladder.currentRound) : null;
    final round = ref
        .watch(ladderRoundProvider(
            (ladderId: ladder.id, round: ladder.currentRound)))
        .valueOrNull;
    final window = round == null
        ? null
        : ladderRoundWindow(round.startDate, ladder.roundDurationDays);

    final divisionId = _divisionId ??
        entry?.divisionId ??
        (ladder.divisions.isEmpty ? '' : ladder.divisions.first.id);
    final division = ladder.divisionById(divisionId);
    final entriesAsync = ref.watch(ladderDivisionEntriesProvider(
        (ladderId: ladder.id, divisionId: divisionId)));
    final roundGroups = ref
            .watch(ladderRoundGroupsProvider(
                (ladderId: ladder.id, round: ladder.currentRound)))
            .valueOrNull ??
        const [];

    return NexaReadableInset(
      builder: (context, inset) => ListView(
        padding: EdgeInsets.fromLTRB(20 + inset, 4, 20 + inset, 40),
        children: [
          if (canJoin)
            LadderJoinCard(ladder: ladder)
          else
            LadderMyGroupCard(
              ladder: ladder,
              entry: entry,
              group: current,
              window: window,
              uid: uid,
              now: now,
            ),
          if (window != null && ladder.isRunning) ...[
            const SizedBox(height: AppSpacing.md),
            _DeadlinesCard(round: ladder.currentRound, window: window),
          ],
          if (entry != null && entry.history.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            _CampaignCard(entry: entry),
          ],
          LadderStagesCard(ladder: ladder),
          LadderAboutCard(ladder: ladder),
          const SizedBox(height: AppSpacing.md),
          LadderSectionCard(
            eyebrow: division?.label,
            title: 'Ranking',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (ladder.divisions.length > 1) ...[
                  LadderChoiceChips<String>(
                    options: [for (final d in ladder.divisions) d.id],
                    selected: divisionId,
                    labelOf: (id) => ladder.divisionById(id)?.label ?? id,
                    onSelected: (id) => setState(() {
                      _divisionId = id;
                      _category = null;
                    }),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                LadderChoiceChips<String?>(
                  options: categoryOptions(division),
                  selected: _category,
                  labelOf: categoryOptionLabel,
                  onSelected: (c) => setState(() => _category = c),
                ),
                const SizedBox(height: AppSpacing.md),
                entriesAsync.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(AppSpacing.xl),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (_, _) =>
                      const LadderNote('Não foi possível carregar a lista.'),
                  data: (entries) => LadderRankingList(
                    entries: filteredRanking(entries, _category),
                    groupByUid: groupIndexByUid(roundGroups, divisionId),
                    uid: uid,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DeadlinesCard extends StatelessWidget {
  const _DeadlinesCard({required this.round, required this.window});

  final int round;
  final LadderRoundWindow window;

  @override
  Widget build(BuildContext context) {
    final rows = [
      (
        'Propor a data',
        'até ${ladderDeadlineDayLabel(window.proposalDeadline)}'
      ),
      (
        'Responder às propostas',
        'até ${ladderDeadlineDayLabel(window.scheduleDeadline)}'
      ),
      ('Último dia de jogo', ladderDeadlineDayLabel(window.endsAt)),
      ('Fechamento', ladderDateTimeLabel(window.closesAt)),
    ];
    final colors = context.themeColors;
    return LadderSectionCard(
      eyebrow: 'Rodada $round',
      title: 'Prazos',
      child: Column(
        children: [
          for (final (label, value) in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(label,
                        style: AppTypography.bodyM
                            .copyWith(color: colors.onSurfaceMuted)),
                  ),
                  Text(value,
                      style: AppTypography.labelL
                          .copyWith(color: colors.onSurface)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Minha campanha: uma linha por rodada fechada.
class _CampaignCard extends StatelessWidget {
  const _CampaignCard({required this.entry});

  final LadderEntry entry;

  String _line(LadderHistoryItem h) => switch (h.outcome) {
        LadderRoundOutcome.idle => 'Sem grupo',
        LadderRoundOutcome.notPlayed => 'Grupo ${h.group ?? '–'} · não jogado',
        LadderRoundOutcome.walkover => h.walkover
            ? 'Grupo ${h.group ?? '–'} · levou W.O.'
            : 'Grupo ${h.group ?? '–'} · grupo com W.O.',
        LadderRoundOutcome.played =>
          'Grupo ${h.group ?? '–'} · ${h.place ?? '–'}º lugar',
      };

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return LadderSectionCard(
      title: 'Minha campanha',
      child: Column(
        children: [
          for (final h in entry.history.reversed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 44,
                    child: Text('R${h.round}',
                        style: AppTypography.monoMeta
                            .copyWith(color: colors.onSurfaceMuted)),
                  ),
                  Expanded(
                    child: Text(_line(h),
                        style: AppTypography.bodyM
                            .copyWith(color: colors.onSurface)),
                  ),
                  if (h.position != null) ...[
                    Text('${h.position}º',
                        style: AppTypography.labelL
                            .copyWith(color: colors.onSurfaceMuted)),
                    const SizedBox(width: 8),
                  ],
                  if (h.outcome != LadderRoundOutcome.idle)
                    LadderMovePill.delta(h.delta ?? 0, walkover: h.walkover),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
