import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/layout/nexa_breakpoints.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/ui/app_snackbar.dart';

import '../../domain/match_ops/match_ops_providers.dart';
import '../../domain/match_ops/schedule_grid_logic.dart';
import '../../domain/match_ops/schedule_grid_queue_logic.dart';
import '../../domain/match_ops/schedule_grid_related_logic.dart';
import '../../domain/tournament_ops/tournament_ops_providers.dart';
import '../../../tournaments/domain/tournament_match.dart';
import 'organizer_match_error.dart';
import 'organizer_match_navigation.dart';
import 'sheets/organizer_schedule_match_sheet.dart';
import 'widgets/organizer_court_schedule_grid_queue.dart';
import 'widgets/organizer_court_schedule_grid_widgets.dart';

/// H1 — Grade do dia.
class OrganizerCourtScheduleGridPage extends ConsumerStatefulWidget {
  const OrganizerCourtScheduleGridPage({
    super.key,
    required this.tournamentId,
  });

  final String tournamentId;

  @override
  ConsumerState<OrganizerCourtScheduleGridPage> createState() =>
      _OrganizerCourtScheduleGridPageState();
}

class _OrganizerCourtScheduleGridPageState
    extends ConsumerState<OrganizerCourtScheduleGridPage> {
  late final ScrollController _gridHorizontalScrollController;
  late final ScrollController _headerHorizontalScrollController;

  /// Partida escolhida na fila do tablet; o próximo toque na grade agenda.
  String? _selectedQueueMatchId;

  /// "Só com as equipes definidas" na fila.
  bool _onlyReady = false;

  /// Uma partida da fila está sendo arrastada até a grade.
  bool _queueDragging = false;

  /// Equipe em foco pelo "Ver jogos": recorta a fila e apaga o resto da grade.
  String? _teamFilterId;

  /// Gravando só a quadra ou removendo o horário da partida selecionada.
  bool _selectionBusy = false;

  /// Onde está o dedo no arraste da fila — a grade rola perto da borda.
  final ValueNotifier<Offset?> _queueDragPosition = ValueNotifier(null);

  @override
  void initState() {
    super.initState();
    _gridHorizontalScrollController = ScrollController();
    _headerHorizontalScrollController = ScrollController();
    _gridHorizontalScrollController.addListener(_syncHeaderHorizontalScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      bootstrapOrganizerTournamentCourts(ref, widget.tournamentId);
    });
  }

  void _syncHeaderHorizontalScroll() {
    if (!_headerHorizontalScrollController.hasClients ||
        !_gridHorizontalScrollController.hasClients) {
      return;
    }
    final offset = _gridHorizontalScrollController.offset;
    if (_headerHorizontalScrollController.offset != offset) {
      _headerHorizontalScrollController.jumpTo(offset);
    }
  }

  @override
  void dispose() {
    _gridHorizontalScrollController.removeListener(_syncHeaderHorizontalScroll);
    _gridHorizontalScrollController.dispose();
    _headerHorizontalScrollController.dispose();
    _queueDragPosition.dispose();
    super.dispose();
  }

  /// Nome da categoria de cada partida, como no portal: em torneio de
  /// categoria única a etiqueta repetiria em todo card e fica vazia.
  Map<String, String> _categoryNames(
    List<TournamentMatch> matches,
    List<OrganizerTournamentCategorySummary> categories,
  ) {
    if (categories.length < 2) return const {};
    final nameById = {
      for (final category in categories)
        category.categoryId.trim(): category.name.trim(),
    };
    return {
      for (final match in matches)
        match.id: nameById[match.categoryId.trim()] ??
            MatchOpsLogic.categoryCompactLabel(
              categoryId: match.categoryId,
              categories: categories,
            ),
    };
  }

  /// Partidas com quadra e horário em cada dia — o número no chip do dia.
  Map<String, int> _scheduledCountByDay(
    List<String> dayKeys,
    List<TournamentMatch> matches,
  ) {
    return {
      for (final key in dayKeys)
        key: ScheduleGridLogic.scheduledMatches(
          MatchOpsLogic.matchesForDay(matches, key),
        ).length,
    };
  }

  Map<String, List<TournamentMatch>> _categoryMatchesByCategoryId(
    List<TournamentMatch> matches,
  ) {
    final map = <String, List<TournamentMatch>>{};
    for (final match in matches) {
      map.putIfAbsent(match.categoryId, () => []).add(match);
    }
    return map;
  }

  Future<void> _dropMatch(
    TournamentMatch match,
    String courtId,
    DateTime slotStart,
    TournamentMatchOpsConfig config,
    String dayKey,
  ) async {
    // A rodada KOTC tem duração própria; o servidor impõe a mesma janela ao
    // gravar, então mandar o padrão do torneio só faria a grade piscar errada.
    final end = slotStart.add(
      Duration(minutes: match.scheduleSlotMin(config.defaultMatchDurationMin)),
    );
    try {
      final service = ref.read(organizerMatchScheduleServiceProvider);
      if (match.scheduleTime == null) {
        await service.scheduleMatch(
          matchId: match.id,
          courtId: courtId,
          scheduleTime: slotStart,
          scheduleEndTime: end,
          dayKey: dayKey,
        );
      } else {
        await service.rescheduleMatch(
          matchId: match.id,
          courtId: courtId,
          scheduleTime: slotStart,
          scheduleEndTime: end,
          dayKey: dayKey,
        );
      }
      if (mounted) {
        if (_selectedQueueMatchId == match.id) {
          setState(() => _selectedQueueMatchId = null);
        }
        showAppSnackBar(context, 'Horário atualizado.');
      }
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, friendlyScheduleError(e), isError: true);
      }
    }
  }

  /// Só a quadra, sem horário (`assignMatchCourt`). A seleção fica: o passo
  /// seguinte natural é tocar no horário, como no portal.
  Future<void> _assignCourt(
    TournamentMatch match,
    String? courtId,
    List<TournamentCourt> courts,
  ) async {
    if (_selectionBusy) return;
    setState(() => _selectionBusy = true);
    try {
      await ref
          .read(organizerMatchScheduleServiceProvider)
          .assignMatchCourt(matchId: match.id, courtId: courtId);
      if (!mounted) return;
      String? courtName;
      for (final court in courts) {
        if (court.id == courtId) courtName = court.name;
      }
      showAppSnackBar(
        context,
        ScheduleGridQueueLogic.courtOnlyFeedback(courtName),
      );
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, friendlyScheduleError(e), isError: true);
      }
    } finally {
      if (mounted) setState(() => _selectionBusy = false);
    }
  }

  /// Tira quadra e horário (`unscheduleMatch`) e a partida volta à fila sem
  /// horário. A seleção sai, como no portal.
  Future<void> _unschedule(TournamentMatch match) async {
    if (_selectionBusy) return;
    setState(() => _selectionBusy = true);
    try {
      await ref
          .read(organizerMatchScheduleServiceProvider)
          .unscheduleMatch(matchId: match.id);
      if (!mounted) return;
      setState(() {
        if (_selectedQueueMatchId == match.id) _selectedQueueMatchId = null;
      });
      showAppSnackBar(context, ScheduleGridQueueLogic.unscheduleFeedback);
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, friendlyScheduleError(e), isError: true);
      }
    } finally {
      if (mounted) setState(() => _selectionBusy = false);
    }
  }

  /// "Também jogam" da partida selecionada (`relatedMatches` do portal).
  List<ScheduleGridRelatedMatch> _relatedMatches(
    TournamentMatch selected,
    List<TournamentMatch> allMatches,
    Map<String, List<ScheduleGridRosterMember>> rosterByTeamId,
    Map<String, String> labelById,
  ) {
    return ScheduleGridRelatedLogic.related(
      target: selected,
      allMatches: allMatches,
      rosterByTeamId: rosterByTeamId,
      teamLabel: (match, teamId) =>
          scheduleGridTeamLabel(match, teamId, labelById),
    );
  }

  /// Nome da equipe em foco (`focusTeamLabel` do portal).
  String _teamFilterLabel(
    String teamId,
    List<TournamentMatch> allMatches,
    Map<String, String> labelById,
  ) {
    for (final match in allMatches) {
      if (match.scheduleTeamIds.contains(teamId)) {
        return scheduleGridTeamLabel(match, teamId, labelById);
      }
    }
    return labelById[teamId] ?? 'equipe';
  }

  void _focusTeam(String teamId) => setState(() => _teamFilterId = teamId);

  void _clearTeamFilter() => setState(() => _teamFilterId = null);

  void _toggleQueueSelection(TournamentMatch match) {
    setState(() {
      _selectedQueueMatchId =
          _selectedQueueMatchId == match.id ? null : match.id;
    });
  }

  void _selectDay(String key) {
    setState(() => _selectedQueueMatchId = null);
    ref
        .read(organizerScheduleGridDayKeyProvider(widget.tournamentId).notifier)
        .select(key);
  }

  /// No tablet a fila fica ao lado da grade (ou embaixo, quando a área não
  /// comporta as duas lado a lado), como no portal.
  Widget _layoutWithQueue({required Widget grid, Widget? queue}) {
    if (queue == null) return grid;
    return LayoutBuilder(
      builder: (context, constraints) {
        if (ScheduleGridQueueLogic.fitsBeside(constraints.maxWidth)) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: grid),
              const SizedBox(width: ScheduleGridQueueLogic.panelGap),
              SizedBox(
                width: ScheduleGridQueueLogic.panelWidth,
                child: queue,
              ),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: 3, child: grid),
            const SizedBox(height: ScheduleGridQueueLogic.panelGap),
            Expanded(flex: 2, child: queue),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state =
        ref.watch(organizerMatchOpsStateProvider(widget.tournamentId));
    final courts = state.courts;
    final config = state.config;
    final tournamentDays =
        ref.watch(organizerScheduleGridDayKeysProvider(widget.tournamentId));
    final dayKey =
        ref.watch(organizerScheduleGridDayKeyProvider(widget.tournamentId));
    final allMatches = ref
            .watch(organizerTournamentMatchesProvider(widget.tournamentId))
            .valueOrNull ??
        const <TournamentMatch>[];
    final dayMatches = MatchOpsLogic.matchesForDay(allMatches, dayKey);
    final slots = ScheduleGridLogic.gridTimeSlotsForDay(
      dayKey: dayKey,
      dayMatches: dayMatches,
      defaultDurationMin: config.defaultMatchDurationMin,
    );
    final gridStart = slots.isNotEmpty
        ? slots.first
        : ScheduleGridLogic.gridDayAnchor(dayKey: dayKey, slots: slots);
    final scheduled = ScheduleGridLogic.scheduledMatches(dayMatches);
    final matchesByCourt = ScheduleGridLogic.matchesByCourtId(scheduled);
    final unscheduled = ScheduleGridLogic.unscheduledCount(dayMatches);
    final categories = ref
            .watch(organizerTournamentDetailProvider(widget.tournamentId))
            .valueOrNull
            ?.categories ??
        const [];
    final detail = ref
        .watch(organizerTournamentDetailProvider(widget.tournamentId))
        .valueOrNull;
    final tournamentName = detail?.summary?.name ?? '';
    final categoryNames = _categoryNames(allMatches, categories);
    final categoryMatchesByCategoryId =
        _categoryMatchesByCategoryId(allMatches);
    final categoryTones = ScheduleGridLogic.categoryTones([
      for (final category in categories) category.categoryId,
    ]);
    final enrichedByMatchId = ref
            .watch(organizerMatchCardsByIdProvider(widget.tournamentId))
            .valueOrNull ??
        const {};
    final wide = MediaQuery.sizeOf(context).width >= 600;
    final canSchedule = unscheduled > 0;
    final tablet =
        NexaBreakpoints.usesNavigationRail(MediaQuery.sizeOf(context));
    final rosterByTeamId = scheduleGridRosterByTeamId(enrichedByMatchId);
    final teamLabelById = scheduleGridTeamLabelById(enrichedByMatchId);
    // "Ver jogos": só as partidas da equipe em foco ficam na fila e acesas.
    final teamFilterId = _teamFilterId;
    final teamScope = teamFilterId == null
        ? null
        : ScheduleGridRelatedLogic.teamMatchIds(
            allMatches,
            teamFilterId,
            rosterByTeamId: rosterByTeamId,
          );
    final scopedMatches = teamScope == null
        ? allMatches
        : [
            for (final match in allMatches)
              if (teamScope.contains(match.id)) match,
          ];
    final dimmedMatchIds = teamScope == null
        ? const <String>{}
        : {
            for (final match in scheduled)
              if (!teamScope.contains(match.id)) match.id,
          };
    final queue = ScheduleGridQueueLogic.queue(
      allMatches: scopedMatches,
      onGridIds: {for (final match in scheduled) match.id},
      onlyReady: _onlyReady,
    );
    TournamentMatch? selectedQueueMatch;
    for (final match in queue) {
      if (match.id == _selectedQueueMatchId) selectedQueueMatch = match;
    }
    final selectedForActions = selectedQueueMatch;
    final related = tablet && selectedForActions != null
        ? _relatedMatches(
            selectedForActions,
            allMatches,
            rosterByTeamId,
            teamLabelById,
          )
        : const <ScheduleGridRelatedMatch>[];
    final relatedMatchIds = ScheduleGridRelatedLogic.highlightIds(related);
    final queuePanel = tablet && courts.isNotEmpty
        ? ScheduleGridQueuePanel(
            matches: queue,
            courts: courts,
            selectedMatch: selectedQueueMatch,
            onlyReady: _onlyReady,
            defaultDurationMin: config.defaultMatchDurationMin,
            categoryNamesByMatchId: categoryNames,
            categoryTones: categoryTones,
            categoryMatchesByCategoryId: categoryMatchesByCategoryId,
            enrichedByMatchId: enrichedByMatchId,
            onSelect: _toggleQueueSelection,
            onDismissSelection: () =>
                setState(() => _selectedQueueMatchId = null),
            onOnlyReadyChanged: (value) => setState(() => _onlyReady = value),
            onDragStarted: (_) => setState(() => _queueDragging = true),
            onDragUpdate: (position) => _queueDragPosition.value = position,
            busy: _selectionBusy,
            related: related,
            onFocusTeam: _focusTeam,
            filtered: teamScope != null,
            onUnschedule: selectedForActions == null
                ? null
                : () => _unschedule(selectedForActions),
            onCourtChange: selectedForActions == null
                ? null
                : (courtId) =>
                    _assignCourt(selectedForActions, courtId, courts),
            onDragEnded: () {
              _queueDragPosition.value = null;
              setState(() => _queueDragging = false);
            },
          )
        : null;

    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ScheduleGridHeader(
              title: 'Agendamento de jogos',
              subtitle: tournamentName,
              onBack: () => context.pop(),
              actions: [
                ScheduleGridMiniButton(
                  icon: Icons.schedule_rounded,
                  label: 'Auto-agendar dia',
                  onPressed: canSchedule
                      ? () => context.push(
                            organizerMatchAutoSchedulePath(widget.tournamentId),
                          )
                      : null,
                ),
                // No tablet a fila já está ao lado da grade.
                if (!tablet)
                  ScheduleGridMiniButton(
                    icon: Icons.format_list_bulleted_rounded,
                    label: unscheduled > 0
                        ? 'Fila de partidas ($unscheduled)'
                        : 'Fila de partidas',
                    onPressed: canSchedule
                        ? () => context.push(
                              organizerMatchSchedulePickPath(
                                  widget.tournamentId),
                            )
                        : null,
                  ),
              ],
            ),
            Expanded(
              child: Padding(
                padding: wide
                    ? const EdgeInsets.fromLTRB(32, 22, 32, 28)
                    : const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (tournamentDays.isNotEmpty) ...[
                      ScheduleGridDayChips(
                        dayKeys: tournamentDays,
                        selectedDayKey: dayKey,
                        scheduledCountByDay: _scheduledCountByDay(
                          tournamentDays,
                          scopedMatches,
                        ),
                        onDaySelected: _selectDay,
                      ),
                      SizedBox(height: wide ? 18 : 14),
                    ],
                    if (teamFilterId != null) ...[
                      Align(
                        alignment: Alignment.centerLeft,
                        child: ScheduleGridTeamFilterChip(
                          teamLabel: _teamFilterLabel(
                            teamFilterId,
                            allMatches,
                            teamLabelById,
                          ),
                          onClear: _clearTeamFilter,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Expanded(
                      child: _layoutWithQueue(
                        queue: queuePanel,
                        grid: courts.isEmpty
                            ? const ScheduleGridEmptyCard(
                                title: 'Quadras não configuradas',
                                message: 'A grade tira as quadras do torneio. '
                                    'Configure as quadras do evento pra liberar '
                                    'o agendamento.',
                              )
                            : ScheduleGridCard(
                                padding: wide ? 20 : 12,
                                child: LayoutBuilder(
                                  builder: (context, constraints) {
                                    final courtColumnWidth = ScheduleGridLogic
                                        .fittedCourtColumnWidth(
                                      availableWidth: constraints.maxWidth,
                                      courtCount: courts.length,
                                    );
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        ScheduleGridCourtHeaders(
                                          courts: courts,
                                          timeColumnWidth:
                                              ScheduleGridLogic.timeColumnWidth,
                                          courtColumnWidth: courtColumnWidth,
                                          horizontalScrollController:
                                              _headerHorizontalScrollController,
                                        ),
                                        Expanded(
                                          child: ScheduleGridBody(
                                            courts: courts,
                                            slots: slots,
                                            gridStart: gridStart,
                                            matchesByCourt: matchesByCourt,
                                            dimmedMatchIds: dimmedMatchIds,
                                            relatedMatchIds: relatedMatchIds,
                                            categoryLabelsByMatchId:
                                                categoryNames,
                                            categoryAccentByCategoryId:
                                                categoryTones,
                                            categoryMatchesByCategoryId:
                                                categoryMatchesByCategoryId,
                                            enrichedByMatchId:
                                                enrichedByMatchId,
                                            defaultDurationMin:
                                                config.defaultMatchDurationMin,
                                            selectedDayKey: dayKey,
                                            horizontalScrollController:
                                                _gridHorizontalScrollController,
                                            courtColumnWidth: courtColumnWidth,
                                            armedMatch: selectedQueueMatch,
                                            externalDragging: _queueDragging,
                                            externalDragPosition:
                                                _queueDragPosition,
                                            onMatchTap: (match) =>
                                                showOrganizerScheduleMatchSheet(
                                              context,
                                              tournamentId: widget.tournamentId,
                                              match: match,
                                              courts: courts,
                                              allMatches: allMatches,
                                              config: config,
                                              dayKey: dayKey,
                                            ),
                                            onDropMatch:
                                                (match, courtId, slotStart) =>
                                                    _dropMatch(
                                              match,
                                              courtId,
                                              slotStart,
                                              config,
                                              dayKey,
                                            ),
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
