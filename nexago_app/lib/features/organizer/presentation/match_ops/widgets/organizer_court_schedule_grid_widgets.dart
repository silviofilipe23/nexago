import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:nexago_app/core/time/nexago_event_timezone.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';

import '../../../../tournaments/domain/tournament_match.dart';
import '../../../../tournaments/domain/tournament_match_card_view_model.dart';
import '../../../../tournaments/domain/tournament_match_display.dart';
import '../../../domain/match_ops/match_ops_models.dart';
import '../../../domain/match_ops/schedule_grid_logic.dart';
import '../../../domain/match_ops/schedule_logic.dart';
import 'organizer_court_schedule_grid_card.dart';
import 'organizer_court_schedule_grid_chrome.dart';
import 'organizer_schedule_pick_widgets.dart';

export 'organizer_court_schedule_grid_card.dart';
export 'organizer_court_schedule_grid_chrome.dart';

String scheduleGridTeamLine({
  required TournamentMatch match,
  required bool sideA,
  TournamentMatchCardViewModel? enriched,
}) {
  final label = schedulePickTeamData(
    match: match,
    sideA: sideA,
    enriched: enriched,
  ).label;
  return ScheduleGridLogic.teamLine(description: label);
}

class ScheduleGridDayPicker extends StatelessWidget {
  const ScheduleGridDayPicker({
    super.key,
    required this.tournamentDays,
    required this.selectedDayKey,
    required this.onDaySelected,
  });

  final List<String> tournamentDays;
  final String selectedDayKey;
  final ValueChanged<String> onDaySelected;

  DateTime? _dayKeyToLocalDate(String dayKey) {
    final anchor = nexagoEventDayKeyAnchor(dayKey);
    if (anchor == null) return null;
    return toNexagoEventLocal(anchor);
  }

  Future<void> _openCalendar(BuildContext context) async {
    if (tournamentDays.isEmpty) return;
    final first = _dayKeyToLocalDate(tournamentDays.first);
    final last = _dayKeyToLocalDate(tournamentDays.last);
    final initial = _dayKeyToLocalDate(selectedDayKey) ?? first;
    if (first == null || last == null || initial == null) return;

    final picked = await showDatePicker(
      context: context,
      locale: const Locale('pt', 'BR'),
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      helpText: 'Selecionar dia',
      cancelText: 'Cancelar',
      confirmText: 'OK',
    );
    if (picked == null) return;
    onDaySelected(ScheduleLogic.dayKeyFromDate(picked));
  }

  @override
  Widget build(BuildContext context) {
    final selectedLabel = ScheduleGridLogic.programDayDateLabel(selectedDayKey);

    if (tournamentDays.length <= 1) {
      return Row(
        children: [
          Icon(
            Icons.calendar_today_rounded,
            size: 14,
            color: context.themeColors.onSurfaceMuted,
          ),
          const SizedBox(width: 6),
          Text(
            selectedLabel,
            style: AppTypography.soraRegular(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: context.themeColors.onSurfaceMuted,
            ),
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: tournamentDays.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final dayKey = tournamentDays[index];
                final selected = dayKey == selectedDayKey;
                return FilterChip(
                  label: Text(
                    ScheduleGridLogic.programDayChipLabel(dayKey),
                    style: AppTypography.mono(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: selected
                          ? Colors.white
                          : context.themeColors.onSurfaceMuted,
                    ),
                  ),
                  selected: selected,
                  showCheckmark: false,
                  onSelected: (_) => onDaySelected(dayKey),
                  selectedColor: AppColors.brand,
                  backgroundColor: context.themeColors.surfaceRaised,
                  side: BorderSide(
                    color: selected
                        ? AppColors.brand
                        : context.themeColors.onSurfaceMuted.withValues(
                            alpha: 0.2,
                          ),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  visualDensity: VisualDensity.compact,
                );
              },
            ),
          ),
        ),
        const SizedBox(width: 4),
        ScheduleGridRoundIconButton(
          icon: Icons.calendar_month_rounded,
          onPressed: () => _openCalendar(context),
        ),
      ],
    );
  }
}

/// Nomes das quadras sobre as colunas (`og-agenda-col-label`).
class ScheduleGridCourtHeaders extends StatelessWidget {
  const ScheduleGridCourtHeaders({
    super.key,
    required this.courts,
    required this.timeColumnWidth,
    required this.courtColumnWidth,
    this.horizontalScrollController,
  });

  final List<TournamentCourt> courts;
  final double timeColumnWidth;
  final double courtColumnWidth;
  final ScrollController? horizontalScrollController;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      controller: horizontalScrollController,
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          SizedBox(width: timeColumnWidth),
          for (final court in courts)
            SizedBox(
              width: courtColumnWidth,
              child: Text(
                court.name.trim().isNotEmpty ? court.name : court.id,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTypography.soraRegular(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: context.themeColors.onSurface,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class ScheduleGridBody extends StatefulWidget {
  const ScheduleGridBody({
    super.key,
    required this.courts,
    required this.slots,
    required this.gridStart,
    required this.matchesByCourt,
    required this.categoryLabelsByMatchId,
    required this.categoryAccentByCategoryId,
    required this.categoryMatchesByCategoryId,
    required this.enrichedByMatchId,
    required this.defaultDurationMin,
    required this.selectedDayKey,
    required this.onMatchTap,
    required this.onDropMatch,
    this.horizontalScrollController,
    this.courtColumnWidth = ScheduleGridLogic.courtColumnWidth,
    this.armedMatch,
    this.externalDragging = false,
    this.externalDragPosition,
    this.dimmedMatchIds = const {},
    this.relatedMatchIds = const {},
  });

  final List<TournamentCourt> courts;
  final List<DateTime> slots;
  final DateTime gridStart;
  final Map<String, List<TournamentMatch>> matchesByCourt;

  /// Partida escolhida na fila: com ela, tocar num horário livre agenda.
  final TournamentMatch? armedMatch;

  /// Uma partida da fila está sendo arrastada sobre a grade.
  final bool externalDragging;

  /// Posição global do dedo no arraste que vem da fila (nula fora dele). A
  /// grade rola sozinha perto da borda, como no arraste de um card dela.
  final ValueListenable<Offset?>? externalDragPosition;

  /// Partidas fora do recorte ("Ver jogos"): ficam apagadas na grade.
  final Set<String> dimmedMatchIds;

  /// Outros jogos dos mesmos atletas da partida selecionada: contornados.
  final Set<String> relatedMatchIds;

  /// Nome da categoria de cada partida. Vazio quando o torneio tem uma
  /// categoria só — repetiria em todo card, e o portal também omite.
  final Map<String, String> categoryLabelsByMatchId;

  /// Cor de identificação de cada categoria (ver
  /// [ScheduleGridLogic.categoryTones]).
  final Map<String, Color> categoryAccentByCategoryId;
  final Map<String, List<TournamentMatch>> categoryMatchesByCategoryId;
  final Map<String, TournamentMatchCardViewModel> enrichedByMatchId;
  final int defaultDurationMin;
  final String selectedDayKey;
  final ValueChanged<TournamentMatch> onMatchTap;
  final Future<void> Function(
    TournamentMatch match,
    String courtId,
    DateTime slotStart,
  ) onDropMatch;
  final ScrollController? horizontalScrollController;

  /// Largura de cada coluna de quadra (ver
  /// [ScheduleGridLogic.fittedCourtColumnWidth]).
  final double courtColumnWidth;

  @override
  State<ScheduleGridBody> createState() => _ScheduleGridBodyState();
}

class _ScheduleGridBodyState extends State<ScheduleGridBody> {
  late final ScrollController _verticalScrollController;
  final GlobalKey _viewportKey = GlobalKey();
  Timer? _autoScrollTimer;
  double _autoScrollDelta = 0;
  String? _scrolledForDayKey;
  String? _draggingMatchId;
  String? _savingMatchId;

  static const _autoScrollEdgeSize = 88.0;
  static const _autoScrollMaxSpeed = 24.0;

  /// Folga no topo para o rótulo da primeira hora, que sobe 6 px da linha.
  static const _topInset = 8.0;

  @override
  void initState() {
    super.initState();
    _verticalScrollController = ScrollController();
    widget.externalDragPosition?.addListener(_onExternalDragMoved);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToInitial());
  }

  @override
  void didUpdateWidget(covariant ScheduleGridBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.externalDragPosition != widget.externalDragPosition) {
      oldWidget.externalDragPosition?.removeListener(_onExternalDragMoved);
      widget.externalDragPosition?.addListener(_onExternalDragMoved);
    }
    if (oldWidget.selectedDayKey != widget.selectedDayKey) {
      _scrolledForDayKey = null;
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToInitial());
    }
  }

  DateTime get _gridEnd => widget.slots.isNotEmpty
      ? widget.slots.last.add(
          const Duration(minutes: ScheduleGridLogic.slotMinutes),
        )
      : widget.gridStart;

  ScheduleGridScale _scale() => ScheduleGridLogic.gridScale(
        slots: widget.slots,
        gridStart: widget.gridStart,
        matches: [for (final list in widget.matchesByCourt.values) ...list],
        defaultDurationMin: widget.defaultDurationMin,
      );

  void _onDragStarted(TournamentMatch match) {
    setState(() => _draggingMatchId = match.id);
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (_draggingMatchId == null) return;
    _autoScrollToward(details.globalPosition.dy);
  }

  /// Arraste vindo da fila: mesma rolagem pela borda do arraste interno.
  void _onExternalDragMoved() {
    final position = widget.externalDragPosition?.value;
    if (position == null) {
      _stopAutoScroll();
      return;
    }
    _autoScrollToward(position.dy);
  }

  void _autoScrollToward(double globalY) {
    _autoScrollDelta = _autoScrollDeltaForGlobalY(globalY);
    if (_autoScrollDelta != 0) {
      _ensureAutoScrollTimer();
    } else {
      _stopAutoScroll();
    }
  }

  void _onDragEnded() {
    _stopAutoScroll();
    if (_draggingMatchId == null) return;
    setState(() => _draggingMatchId = null);
  }

  double _autoScrollDeltaForGlobalY(double globalY) {
    final box = _viewportKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return 0;

    final top = box.localToGlobal(Offset.zero).dy;
    final bottom = top + box.size.height;

    if (globalY < top + _autoScrollEdgeSize) {
      final intensity =
          ((top + _autoScrollEdgeSize) - globalY) / _autoScrollEdgeSize;
      return -_autoScrollMaxSpeed * intensity.clamp(0.0, 1.0);
    }
    if (globalY > bottom - _autoScrollEdgeSize) {
      final intensity =
          (globalY - (bottom - _autoScrollEdgeSize)) / _autoScrollEdgeSize;
      return _autoScrollMaxSpeed * intensity.clamp(0.0, 1.0);
    }
    return 0;
  }

  void _ensureAutoScrollTimer() {
    if (_autoScrollTimer != null) return;
    _autoScrollTimer = Timer.periodic(const Duration(milliseconds: 16), (_) {
      if (_autoScrollDelta == 0 || !_verticalScrollController.hasClients) {
        _stopAutoScroll();
        return;
      }
      final position = _verticalScrollController.position;
      final next = (position.pixels + _autoScrollDelta).clamp(
        0.0,
        position.maxScrollExtent,
      );
      if (next == position.pixels) {
        _stopAutoScroll();
        return;
      }
      _verticalScrollController.jumpTo(next);
    });
  }

  void _stopAutoScroll() {
    _autoScrollTimer?.cancel();
    _autoScrollTimer = null;
    _autoScrollDelta = 0;
  }

  Future<void> _handleDropMatch(
    TournamentMatch match,
    String courtId,
    DateTime slotStart,
  ) async {
    _stopAutoScroll();
    setState(() {
      _draggingMatchId = null;
      _savingMatchId = match.id;
    });
    try {
      await widget.onDropMatch(match, courtId, slotStart);
    } finally {
      if (mounted) {
        setState(() => _savingMatchId = null);
      }
    }
  }

  @override
  void dispose() {
    widget.externalDragPosition?.removeListener(_onExternalDragMoved);
    _stopAutoScroll();
    _verticalScrollController.dispose();
    super.dispose();
  }

  void _scrollToInitial() {
    if (_scrolledForDayKey == widget.selectedDayKey) return;
    if (!_verticalScrollController.hasClients) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToInitial());
      return;
    }

    final scale = _scale();
    final todayKey = ScheduleLogic.dayKeyFromDate(nexagoEventNow());
    double targetOffset = 0;

    if (widget.selectedDayKey == todayKey) {
      final nowOffset = ScheduleGridLogic.nowLineOffset(
        gridStart: widget.gridStart,
        gridEnd: _gridEnd,
        scale: scale,
      );
      if (nowOffset != null) {
        targetOffset = nowOffset - ScheduleGridLogic.slotHeight * 2;
      }
    } else {
      double? firstStart;
      for (final list in widget.matchesByCourt.values) {
        for (final match in list) {
          if (match.scheduleTime == null) continue;
          final start = ScheduleGridLogic.matchStartMinute(
            match: match,
            gridStart: widget.gridStart,
          );
          if (firstStart == null || start < firstStart) firstStart = start;
        }
      }
      if (firstStart != null) {
        targetOffset =
            scale.minuteToY(firstStart) - ScheduleGridLogic.slotHeight;
      }
    }

    _verticalScrollController.jumpTo(
      targetOffset.clamp(
        0.0,
        _verticalScrollController.position.maxScrollExtent,
      ),
    );
    _scrolledForDayKey = widget.selectedDayKey;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final slots = widget.slots;
    final scale = _scale();
    const gutter = ScheduleGridLogic.timeColumnWidth;
    final columnWidth = widget.courtColumnWidth;
    final slotYs = [
      for (var i = 0; i <= slots.length; i++)
        scale.minuteToY((i * ScheduleGridLogic.slotMinutes).toDouble()),
    ];
    final gridHeight = scale.totalHeight;
    final showNowLine =
        widget.selectedDayKey == ScheduleLogic.dayKeyFromDate(nexagoEventNow());

    return Stack(
      fit: StackFit.expand,
      children: [
        SingleChildScrollView(
          key: _viewportKey,
          controller: _verticalScrollController,
          padding: const EdgeInsets.only(top: _topInset, bottom: 16),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            controller: widget.horizontalScrollController,
            child: SizedBox(
              width: gutter + columnWidth * widget.courts.length,
              height: gridHeight + 10,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _ScheduleGridLinesPainter(
                        slotYs: slotYs.sublist(0, slots.length),
                        hourMarks: [
                          for (final slot in slots)
                            toNexagoEventLocal(slot).minute == 0,
                        ],
                        gutter: gutter,
                        columnWidth: columnWidth,
                        columnCount: widget.courts.length,
                        gridHeight: gridHeight,
                        lineColor: colors.onSurface.withValues(alpha: 0.08),
                      ),
                    ),
                  ),
                  for (var i = 0; i < slots.length; i++)
                    Positioned(
                      top: slotYs[i] - 6,
                      left: 0,
                      width: 42,
                      child: _ScheduleGridHourLabel(slot: slots[i]),
                    ),
                  for (var c = 0; c < widget.courts.length; c++)
                    Positioned(
                      left: gutter + columnWidth * c,
                      top: 0,
                      width: columnWidth,
                      height: gridHeight,
                      child: _ScheduleGridCourtColumn(
                        court: widget.courts[c],
                        slots: slots,
                        slotYs: slotYs,
                        scale: scale,
                        gridStart: widget.gridStart,
                        matches: widget.matchesByCourt[widget.courts[c].id] ??
                            const [],
                        categoryNamesByMatchId: widget.categoryLabelsByMatchId,
                        categoryTones: widget.categoryAccentByCategoryId,
                        categoryMatchesByCategoryId:
                            widget.categoryMatchesByCategoryId,
                        enrichedByMatchId: widget.enrichedByMatchId,
                        defaultDurationMin: widget.defaultDurationMin,
                        columnWidth: columnWidth,
                        dragActive:
                            _draggingMatchId != null || widget.externalDragging,
                        onSlotTap: widget.armedMatch == null
                            ? null
                            : (courtId, slotStart) => _handleDropMatch(
                                  widget.armedMatch!,
                                  courtId,
                                  slotStart,
                                ),
                        savingMatchId: _savingMatchId,
                        dimmedMatchIds: widget.dimmedMatchIds,
                        relatedMatchIds: widget.relatedMatchIds,
                        onMatchTap: widget.onMatchTap,
                        onDropMatch: _handleDropMatch,
                        onDragStarted: _onDragStarted,
                        onDragUpdate: _onDragUpdate,
                        onDragEnded: _onDragEnded,
                      ),
                    ),
                  if (showNowLine)
                    _ScheduleGridNowLineOverlay(
                      gridStart: widget.gridStart,
                      gridEnd: _gridEnd,
                      scale: scale,
                    ),
                ],
              ),
            ),
          ),
        ),
        if (_savingMatchId != null)
          Positioned.fill(
            child: ColoredBox(
              color: Colors.black.withValues(alpha: 0.06),
              child: Center(
                child: Material(
                  color: colors.surfaceCard,
                  elevation: 2,
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 14,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colors.brand,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'Atualizando horário…',
                          style: AppTypography.soraRegular(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: colors.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Hora cheia em destaque; meia hora menor e mais apagada, como no portal.
class _ScheduleGridHourLabel extends StatelessWidget {
  const _ScheduleGridHourLabel({required this.slot});

  final DateTime slot;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final fullHour = toNexagoEventLocal(slot).minute == 0;
    return Text(
      ScheduleGridLogic.timeLabel(slot),
      textAlign: TextAlign.right,
      style: AppTypography.mono(
        fontSize: fullHour ? 10.5 : 9.5,
        fontWeight: fullHour ? FontWeight.w600 : FontWeight.w500,
        color: colors.onSurfaceMuted.withValues(alpha: fullHour ? 1 : 0.8),
        height: 1.15,
      ),
    );
  }
}

/// Linhas da grade: hora cheia contínua, meia hora pontilhada, e a borda
/// esquerda de cada coluna de quadra.
class _ScheduleGridLinesPainter extends CustomPainter {
  const _ScheduleGridLinesPainter({
    required this.slotYs,
    required this.hourMarks,
    required this.gutter,
    required this.columnWidth,
    required this.columnCount,
    required this.gridHeight,
    required this.lineColor,
  });

  final List<double> slotYs;
  final List<bool> hourMarks;
  final double gutter;
  final double columnWidth;
  final int columnCount;
  final double gridHeight;
  final Color lineColor;

  static const double _dot = 1;
  static const double _dotGap = 2;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 1;
    final right = gutter + columnWidth * columnCount;
    for (var i = 0; i < slotYs.length; i++) {
      final y = slotYs[i] + 0.5;
      if (hourMarks[i]) {
        canvas.drawLine(Offset(gutter, y), Offset(right, y), paint);
        continue;
      }
      for (var x = gutter; x < right; x += _dot + _dotGap) {
        canvas.drawLine(Offset(x, y), Offset(x + _dot, y), paint);
      }
    }
    for (var c = 0; c < columnCount; c++) {
      final x = gutter + columnWidth * c + 0.5;
      canvas.drawLine(Offset(x, 0), Offset(x, gridHeight), paint);
    }
  }

  @override
  bool shouldRepaint(_ScheduleGridLinesPainter oldDelegate) =>
      oldDelegate.slotYs != slotYs ||
      oldDelegate.gutter != gutter ||
      oldDelegate.columnWidth != columnWidth ||
      oldDelegate.columnCount != columnCount ||
      oldDelegate.gridHeight != gridHeight ||
      oldDelegate.lineColor != lineColor;
}

/// Atualiza só a linha “agora” — evita rebuild da grade inteira a cada 30s.
class _ScheduleGridNowLineOverlay extends StatefulWidget {
  const _ScheduleGridNowLineOverlay({
    required this.gridStart,
    required this.gridEnd,
    required this.scale,
  });

  final DateTime gridStart;
  final DateTime gridEnd;
  final ScheduleGridScale scale;

  @override
  State<_ScheduleGridNowLineOverlay> createState() =>
      _ScheduleGridNowLineOverlayState();
}

class _ScheduleGridNowLineOverlayState
    extends State<_ScheduleGridNowLineOverlay> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nowOffset = ScheduleGridLogic.nowLineOffset(
      gridStart: widget.gridStart,
      gridEnd: widget.gridEnd,
      scale: widget.scale,
    );
    if (nowOffset == null) return const SizedBox.shrink();
    return Positioned(
      top: nowOffset - ScheduleGridNowLine.height / 2,
      left: 0,
      right: 0,
      height: ScheduleGridNowLine.height,
      child: const IgnorePointer(child: ScheduleGridNowLine()),
    );
  }
}

/// Hora atual (`og-agenda-now`): "agora" na calha das horas e uma linha
/// vermelha de 1,5 px por cima das quadras.
class ScheduleGridNowLine extends StatelessWidget {
  const ScheduleGridNowLine({super.key});

  static const double height = 16;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return SizedBox(
      height: height,
      child: Row(
        children: [
          SizedBox(
            width: 46,
            child: Text(
              'agora',
              textAlign: TextAlign.right,
              style: AppTypography.mono(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                color: colors.live,
                height: 1.1,
              ),
            ),
          ),
          const SizedBox(width: ScheduleGridLogic.timeColumnWidth - 46),
          Expanded(child: Container(height: 1.5, color: colors.live)),
        ],
      ),
    );
  }
}

class _ScheduleGridCourtColumn extends StatelessWidget {
  const _ScheduleGridCourtColumn({
    required this.court,
    required this.slots,
    required this.slotYs,
    required this.scale,
    required this.gridStart,
    required this.matches,
    required this.categoryNamesByMatchId,
    required this.categoryTones,
    required this.categoryMatchesByCategoryId,
    required this.enrichedByMatchId,
    required this.defaultDurationMin,
    required this.columnWidth,
    required this.dragActive,
    this.onSlotTap,
    required this.savingMatchId,
    this.dimmedMatchIds = const {},
    this.relatedMatchIds = const {},
    required this.onMatchTap,
    required this.onDropMatch,
    required this.onDragStarted,
    required this.onDragUpdate,
    required this.onDragEnded,
  });

  final TournamentCourt court;
  final List<DateTime> slots;
  final List<double> slotYs;
  final ScheduleGridScale scale;
  final DateTime gridStart;
  final List<TournamentMatch> matches;
  final Map<String, String> categoryNamesByMatchId;
  final Map<String, Color> categoryTones;
  final Map<String, List<TournamentMatch>> categoryMatchesByCategoryId;
  final Map<String, TournamentMatchCardViewModel> enrichedByMatchId;
  final int defaultDurationMin;
  final double columnWidth;
  final bool dragActive;

  /// Com uma partida escolhida na fila, o toque no slot agenda ali.
  final void Function(String courtId, DateTime slotStart)? onSlotTap;
  final String? savingMatchId;

  /// Fora do filtro por equipe: o card fica apagado (`.foreign` do portal).
  final Set<String> dimmedMatchIds;

  /// Mesmos atletas da partida selecionada: contorno tracejado e nunca
  /// apagado, mesmo fora do filtro (`.related { opacity: 1 }` do portal).
  final Set<String> relatedMatchIds;
  final ValueChanged<TournamentMatch> onMatchTap;
  final Future<void> Function(
    TournamentMatch match,
    String courtId,
    DateTime slotStart,
  ) onDropMatch;
  final ValueChanged<TournamentMatch> onDragStarted;
  final ValueChanged<DragUpdateDetails> onDragUpdate;
  final VoidCallback onDragEnded;

  /// Recuo do card dentro da coluna (`left/right: 3px` no portal).
  static const double _inset = 3;

  /// Card fora do filtro (`.og-agenda-block.foreign { opacity: 0.4 }`).
  static const double _dimmedOpacity = 0.4;

  ScheduleGridMatchCard _card(TournamentMatch match, {bool saving = false}) {
    final enriched = enrichedByMatchId[match.id];
    final phase = ScheduleGridLogic.matchPhase(match);
    final score = phase == ScheduleGridMatchPhase.upcoming
        ? ''
        : ScheduleGridLogic.matchScoreLabel(match);
    return ScheduleGridMatchCard(
      match: match,
      phase: phase,
      timeRange: ScheduleGridLogic.matchTimeRange(
        match,
        defaultDurationMin: defaultDurationMin,
      ),
      sideA: ScheduleGridCardSide.fromTeam(
        schedulePickTeamData(match: match, sideA: true, enriched: enriched),
        match.teamAId,
      ),
      sideB: ScheduleGridCardSide.fromTeam(
        schedulePickTeamData(match: match, sideA: false, enriched: enriched),
        match.teamBId,
      ),
      metaParts: [
        matchNumberLabelForCard(match),
        matchPhaseDisplayLabel(
          match,
          categoryMatches:
              categoryMatchesByCategoryId[match.categoryId] ?? const [],
        ),
        score,
      ],
      categoryName: categoryNamesByMatchId[match.id] ?? '',
      categoryTone: categoryTones[match.categoryId.trim()],
      isSaving: saving,
      onTap: () => onMatchTap(match),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (var i = 0; i < slots.length; i++)
          Positioned(
            top: slotYs[i],
            left: 0,
            right: 0,
            height: slotYs[i + 1] - slotYs[i],
            child: _ScheduleGridDropSlot(
              courtId: court.id,
              slot: slots[i],
              gridStart: gridStart,
              showDropHint: dragActive,
              onDropMatch: onDropMatch,
              onTap: onSlotTap,
            ),
          ),
        for (final match in matches) _positionedCard(match),
      ],
    );
  }

  /// Contorno de "mesmos atletas" vence o apagado do filtro, como no portal.
  Widget _decoratedCard(TournamentMatch match, Widget card) {
    if (relatedMatchIds.contains(match.id)) {
      return ScheduleGridRelatedOutline(
        key: ValueKey('schedule-grid-card-related-${match.id}'),
        child: card,
      );
    }
    if (dimmedMatchIds.contains(match.id)) {
      return Opacity(
        key: ValueKey('schedule-grid-card-dimmed-${match.id}'),
        opacity: _dimmedOpacity,
        child: card,
      );
    }
    return card;
  }

  Widget _positionedCard(TournamentMatch match) {
    final span = ScheduleGridLogic.matchSpan(
      match: match,
      gridStart: gridStart,
      defaultDurationMin: defaultDurationMin,
    );
    final height = scale.blockHeight(span);
    final saving = savingMatchId == match.id;
    final card = _card(match, saving: saving);
    return Positioned(
      top: scale.minuteToY(span.startMin) + 1,
      left: _inset,
      right: _inset,
      height: height,
      child: IgnorePointer(
        ignoring: dragActive || savingMatchId != null,
        child: LongPressDraggable<TournamentMatch>(
          data: match,
          maxSimultaneousDrags: saving ? 0 : 1,
          feedback: Material(
            color: Colors.transparent,
            child: Opacity(
              opacity: 0.92,
              child: SizedBox(
                width: columnWidth - _inset * 2,
                height: height,
                child: _card(match),
              ),
            ),
          ),
          childWhenDragging: const SizedBox.shrink(),
          onDragStarted: () => onDragStarted(match),
          onDragUpdate: onDragUpdate,
          onDragEnd: (_) => onDragEnded(),
          onDraggableCanceled: (_, __) => onDragEnded(),
          child: _decoratedCard(match, card),
        ),
      ),
    );
  }
}

/// Slot de 30 min que recebe a partida arrastada. Com o arrasto sobre ele,
/// fica laranja com contorno, como o slot clicável do portal no hover.
class _ScheduleGridDropSlot extends StatelessWidget {
  const _ScheduleGridDropSlot({
    required this.courtId,
    required this.slot,
    required this.gridStart,
    required this.showDropHint,
    required this.onDropMatch,
    this.onTap,
  });

  final String courtId;
  final DateTime slot;
  final DateTime gridStart;
  final bool showDropHint;
  final void Function(String courtId, DateTime slotStart)? onTap;
  final Future<void> Function(
    TournamentMatch match,
    String courtId,
    DateTime slotStart,
  ) onDropMatch;

  @override
  Widget build(BuildContext context) {
    final target = DragTarget<TournamentMatch>(
      onWillAcceptWithDetails: (_) => showDropHint,
      onAcceptWithDetails: (details) {
        onDropMatch(
          details.data,
          courtId,
          ScheduleGridLogic.slotDateTime(gridStart: gridStart, slot: slot),
        );
      },
      builder: (context, candidate, rejected) {
        final active = showDropHint && candidate.isNotEmpty;
        if (!active) return const SizedBox.expand();
        final brand = context.themeColors.brand;
        return DecoratedBox(
          decoration: BoxDecoration(
            color: brand.withValues(alpha: 0.12),
            border: Border.all(color: brand),
          ),
          child: const SizedBox.expand(),
        );
      },
    );
    final tap = onTap;
    if (tap == null) return target;
    final slotStart = ScheduleGridLogic.slotDateTime(
      gridStart: gridStart,
      slot: slot,
    );
    final time = ScheduleGridLogic.timeLabel(slot);
    return Semantics(
      button: true,
      label: 'Agendar às $time',
      child: GestureDetector(
        key: ValueKey('schedule-grid-slot-$courtId-$time'),
        behavior: HitTestBehavior.opaque,
        onTap: () => tap(courtId, slotStart),
        child: target,
      ),
    );
  }
}
