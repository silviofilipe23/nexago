import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';

import '../../../core/auth/auth_providers.dart';
import '../../../core/errors/friendly_error_message.dart';
import '../../../core/formatting/app_currency_format.dart';
import '../../../core/formatting/app_date_format.dart';
import '../../../core/router/routes.dart';
import '../../../core/ui/app_snackbar.dart';
import '../../../core/ui/app_status_views.dart';
import '../data/waitlist_repository.dart';
import '../domain/arena_booking_confirm_args.dart';
import '../domain/arena_booking_waitlist_entry.dart';
import '../domain/arena_court.dart';
import '../domain/arena_detail_agenda_labels.dart';
import '../domain/arena_detail_logic.dart';
import '../domain/arena_list_item.dart';
import '../domain/arena_peak_rule.dart';
import '../domain/capacity_slots_logic.dart';
import '../domain/court_slots_day_logic.dart';
import '../domain/court_slots_logic.dart';
import '../domain/slots_page_logic.dart';
import '../domain/slots_providers.dart';
import '../domain/slots_suggestion_models.dart';
import '../domain/waitlist_providers.dart';
import 'widgets/arena_detail/arena_detail_agenda_controls.dart';
import 'widgets/slots/capacity_slots_widgets.dart';
import 'widgets/slots/court_slots_day_block.dart';
import 'widgets/slots/court_slots_widgets.dart';

/// Escolha de horário numa arena em que o atleta escolhe a quadra: dia,
/// duração (com o preço), horário e, embaixo do horário, as quadras — livres
/// na frente, ocupadas com a lista de espera. Desenho do canvas Q2. Com o dia
/// lotado em todas as quadras, as sugestões e o aviso do dia vêm embaixo.
class CourtSlotsView extends ConsumerStatefulWidget {
  const CourtSlotsView({
    super.key,
    required this.arena,
    this.initialDate,
    this.initialCourtId,
    this.initialStartTime,
  });

  final ArenaListItem arena;
  final DateTime? initialDate;

  /// Quadra que já vem preferida (card do mapa, vaga da lista de espera).
  final String? initialCourtId;

  /// Horário que já vem escolhido ("Reservar 18:00" no card do mapa).
  final String? initialStartTime;

  @override
  ConsumerState<CourtSlotsView> createState() => _CourtSlotsViewState();
}

class _CourtSlotsViewState extends ConsumerState<CourtSlotsView> {
  static const _calendarDays = 21;
  static const _sidePadding = 16.0;
  static const _sectionGap = 14.0;
  static const _rowGap = 8.0;

  final _courtsSectionKey = GlobalKey();

  late DateTime _selectedDay;
  int? _durationMinutes;
  String? _selectedStart;

  /// Última quadra que o atleta tocou (ou a que veio no link): segue
  /// escolhida nos próximos horários enquanto estiver livre.
  String? _preferredCourtId;

  /// Quadra com a entrada na fila em andamento.
  String? _joiningCourtId;

  /// Traz as quadras para a tela depois de escolher um horário.
  bool _revealCourts = false;

  @override
  void initState() {
    super.initState();
    _selectedDay = slotDayOnly(widget.initialDate ?? DateTime.now());
    final court = widget.initialCourtId?.trim() ?? '';
    if (court.isNotEmpty) _preferredCourtId = court;
    final start = widget.initialStartTime?.trim() ?? '';
    if (start.isNotEmpty) {
      _selectedStart = start.length >= 5 ? start.substring(0, 5) : start;
      _revealCourts = true;
    }
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
      return;
    }
    context.go(
      AppRoutes.arenaDetail.replaceAll(':arenaId', widget.arena.id),
      extra: widget.arena,
    );
  }

  /// Um horário em foco por vez; tocar de novo desfaz.
  void _toggleTime(CourtTime time) => setState(() {
        final same = _selectedStart == time.startTime;
        _selectedStart = same ? null : time.startTime;
        _revealCourts = !same;
      });

  void _scheduleCourtsReveal() {
    _revealCourts = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _courtsSectionKey.currentContext;
      if (!mounted || target == null) return;
      Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  void _goToConfirm(CourtTime time, CourtTimeRow row) {
    final price = row.priceReais;
    if (price == null || price <= 0) {
      showAppSnackBar(
        context,
        'Configure o preço da quadra antes de reservar.',
        isError: true,
      );
      return;
    }
    final sports = row.court.sportTypesLabel.trim();
    context.pushNamed(
      AppRouteNames.arenaBookingConfirm,
      pathParameters: {'arenaId': widget.arena.id},
      extra: ArenaBookingConfirmArgs(
        arenaId: widget.arena.id,
        arenaName: widget.arena.name,
        courtId: row.court.id,
        courtName: row.court.name,
        courtSubtitle: sports.isEmpty || sports == '—' ? null : sports,
        date: _selectedDay,
        startTime: time.startTime,
        endTime: row.endTime,
        amountReais: price,
        selectedSlotStartTimes: row.slotStartTimes,
      ),
    );
  }

  /// Sugestão do dia lotado: outro dia (ou quadra) abre aqui com o horário e
  /// a quadra escolhidos; arena perto abre a tela de horários dela.
  void _onSuggestion(SlotsSuggestion suggestion) {
    switch (suggestion.kind) {
      case SlotsSuggestionKind.alternateCourt:
      case SlotsSuggestionKind.nextDay:
        final date = suggestion.date;
        final start = suggestion.startTime?.trim() ?? '';
        final court = suggestion.courtId?.trim() ?? '';
        setState(() {
          if (date != null) _selectedDay = slotDayOnly(date);
          _selectedStart = start.isEmpty
              ? null
              : (start.length >= 5 ? start.substring(0, 5) : start);
          if (court.isNotEmpty) _preferredCourtId = court;
          _revealCourts = _selectedStart != null;
        });
      case SlotsSuggestionKind.nearbyArena:
        final arena = suggestion.arena;
        final arenaId = suggestion.arenaId ?? '';
        if (arena == null || arenaId.isEmpty) return;
        final params = <String, String>{
          'date': calendarDateKey(suggestion.date ?? _selectedDay),
        };
        final courtId = suggestion.courtId?.trim() ?? '';
        if (courtId.isNotEmpty) params['courtId'] = courtId;
        final start = suggestion.startTime?.trim() ?? '';
        if (start.isNotEmpty) params['startTime'] = start;
        context.pushNamed(
          AppRouteNames.arenaSlots,
          pathParameters: {'arenaId': arenaId},
          extra: arena,
          queryParameters: params,
        );
    }
  }

  /// Quadra ocupada no horário: confirma e entra na fila daquele horário
  /// exato. Se alguém cancelar, o atleta é avisado e tem 15 min para reservar.
  Future<void> _joinWaitlist(CourtTime time, CourtTimeRow row) async {
    final user = ref.read(authServiceProvider).currentUser;
    if (user == null) {
      showAppSnackBar(
        context,
        'Entre na conta para entrar na lista de espera.',
      );
      return;
    }

    final courtName = row.court.name;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.themeColors.surfaceSheet,
        title: const Text('Entrar na lista de espera?'),
        content: Text(
          'Se alguém cancelar ${time.startTime}–${row.endTime} em $courtName, '
          'avisamos você por notificação e você terá 15 minutos para reservar '
          'antes de passar a vez para o próximo da fila.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Agora não'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Entrar na fila'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    setState(() => _joiningCourtId = row.court.id);
    try {
      await ref.read(waitlistRepositoryProvider).join(
            arenaId: widget.arena.id,
            courtId: row.court.id,
            dateKey: calendarDateKey(_selectedDay),
            startTime: time.startTime,
            endTime: row.endTime,
            arenaName: widget.arena.name,
            courtName: courtName,
          );
      if (mounted) {
        showAppSnackBar(
          context,
          'Você entrou na lista de espera! Avisamos se abrir vaga.',
        );
      }
    } on WaitlistException catch (e) {
      if (mounted) {
        showAppSnackBar(context, e.message, isError: !e.isSlotNotFull);
      }
    } on Exception catch (e) {
      if (mounted) {
        showAppSnackBar(
          context,
          friendlyErrorMessage(
            e,
            action: 'Não foi possível entrar na lista de espera',
            logReason: 'court_slots_join_waitlist',
          ),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _joiningCourtId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final arena = widget.arena;
    final now = DateTime.now();
    final today = slotDayOnly(now);
    final dayParams = (arenaId: arena.id, day: _selectedDay);
    final courtsAsync = ref.watch(courtsStreamProvider(arena.id));
    final slotsAsync = ref.watch(arenaDaySlotsProvider(dayParams));
    final peakRules = ref.watch(arenaPeakRulesProvider(arena.id)).valueOrNull ??
        const <ArenaPeakRule>[];

    final courts = bookableCourts(courtsAsync.valueOrNull ?? const []);
    final durations = courtDurationOptions(courts);
    final chosenDuration = _durationMinutes;
    final duration =
        (chosenDuration != null && durations.contains(chosenDuration))
            ? chosenDuration
            : defaultCourtDuration(durations);
    final loading = courtsAsync.isLoading || slotsAsync.isLoading;
    final error = courtsAsync.error ?? slotsAsync.error;
    final times = loading || error != null
        ? const <CourtTime>[]
        : buildCourtTimes(
            daySlots: slotsAsync.valueOrNull ?? const [],
            courts: courts,
            durationMinutes: duration,
            day: _selectedDay,
            now: now,
            peakRules: peakRules,
          );
    CourtTime? time;
    for (final t in times) {
      if (t.startTime == _selectedStart) time = t;
    }
    final selectedTime = time;
    final dayAvailability = loading || error != null || courts.isEmpty
        ? CourtDayAvailability.open
        : courtDayAvailability(
            daySlots: slotsAsync.valueOrNull ?? const [],
            courts: courts,
            day: _selectedDay,
            now: now,
          );
    final dayClosed = dayAvailability != CourtDayAvailability.open;
    final chosenRow = selectedTime == null
        ? null
        : selectedCourtRow(selectedTime, _preferredCourtId);

    // Filas do atleta, para marcar a quadra em que ele já espera. Fica
    // carregada desde a abertura: assim a linha não pisca "Lista de espera"
    // antes de virar "Você está na fila".
    final waitlist = ref.watch(myWaitlistStreamProvider).valueOrNull ??
        const <ArenaBookingWaitlistEntry>[];

    if (_revealCourts && selectedTime != null) _scheduleCourtsReveal();

    final dayLabel = agendaSelectionDayLabel(_selectedDay, today);
    final stripStart = computeSlotsDayStripStart(
      today: now,
      selectedDay: _selectedDay,
      daysCount: _calendarDays,
    );

    return Scaffold(
      backgroundColor: context.themeColors.canvas,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CapacitySlotsHeader(arenaName: arena.name, onBack: _back),
                ArenaDetailAgendaDays(
                  startDay: stripStart,
                  daysCount: _calendarDays,
                  selectedDay: _selectedDay,
                  today: today,
                  horizontalPadding: _sidePadding,
                  onSelect: (d) => setState(() {
                    _selectedDay = slotDayOnly(d);
                    _selectedStart = null;
                  }),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(
                      _sidePadding,
                      _sectionGap,
                      _sidePadding,
                      16,
                    ),
                    children: [
                      if (durations.length > 1 && courts.isNotEmpty) ...[
                        const CapacitySlotsSectionTitle('Duração'),
                        const SizedBox(height: 8),
                        CapacityDurationCards(
                          durations: durations,
                          selectedMinutes: duration,
                          priceLabelFor: (m) => _durationPriceLabel(courts, m),
                          onSelected: (m) =>
                              setState(() => _durationMinutes = m),
                        ),
                        const SizedBox(height: _sectionGap),
                      ],
                      CapacitySlotsSectionTitle(
                        'Que horas?',
                        trailing: dayLabel,
                      ),
                      const SizedBox(height: 8),
                      if (loading)
                        const Padding(
                          padding: EdgeInsets.only(top: 24),
                          child: AppLoadingView(
                            message: 'Carregando horários…',
                          ),
                        )
                      else if (error != null)
                        AppErrorView(
                          title: 'Não foi possível carregar os horários',
                          message: friendlyErrorMessage(
                            error,
                            action: 'Não deu para buscar os horários',
                            logReason: 'court_slots_load',
                          ),
                          onRetry: () {
                            ref.invalidate(courtsStreamProvider(arena.id));
                            ref.invalidate(arenaDaySlotsProvider(dayParams));
                          },
                        )
                      else if (courts.isEmpty)
                        const _InfoLine(
                          'Esta arena ainda não tem quadras para reservar.',
                        )
                      else if (times.isEmpty)
                        dayClosed
                            ? _dayBlock(courts, dayAvailability)
                            : const _InfoLine(
                                'Sem horários neste dia. Escolha outro dia.',
                              )
                      else ...[
                        CourtTimesGrid(
                          times: times,
                          selectedStart: selectedTime?.startTime,
                          onTimeTapped: _toggleTime,
                        ),
                        const SizedBox(height: _sectionGap),
                        if (selectedTime != null) ...[
                          _courtsSection(
                            selectedTime,
                            chosenRow,
                            waitlist,
                            durations,
                          ),
                          if (dayClosed) const SizedBox(height: _sectionGap),
                        ] else if (!dayClosed)
                          _InfoLine(
                            times.every((t) => t.isFull)
                                ? 'Dia lotado. Toque em um horário para entrar '
                                    'na lista de espera de uma quadra.'
                                : 'Escolha um horário para ver as quadras '
                                    'livres.',
                          ),
                        if (dayClosed) _dayBlock(courts, dayAvailability),
                      ],
                    ],
                  ),
                ),
                CapacitySlotsBottomBar(
                  title: selectedTime == null
                      ? 'Escolha um horário'
                      : '$dayLabel · ${selectedTime.startTime}–'
                          '${selectedTime.endTime}',
                  subtitle: _barSubtitle(selectedTime, chosenRow, duration),
                  onContinue: selectedTime == null || chosenRow == null
                      ? null
                      : () => _goToConfirm(selectedTime, chosenRow),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Dia lotado ou sem grade: aviso, sugestões e "Avisar quando liberar".
  Widget _dayBlock(List<ArenaCourt> courts, CourtDayAvailability availability) {
    return CourtSlotsDayBlock(
      arena: widget.arena,
      courts: courts,
      day: _selectedDay,
      availability: availability,
      onSuggestionAction: _onSuggestion,
    );
  }

  /// "Quadras às 18:00" e uma linha por quadra.
  Widget _courtsSection(
    CourtTime time,
    CourtTimeRow? chosenRow,
    List<ArenaBookingWaitlistEntry> waitlist,
    List<int> durations,
  ) {
    return Column(
      key: _courtsSectionKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CapacitySlotsSectionTitle('Quadras às ${time.startTime}'),
        for (final row in time.rows) ...[
          const SizedBox(height: _rowGap),
          _courtRow(time, row, chosenRow, waitlist, durations),
        ],
      ],
    );
  }

  Widget _courtRow(
    CourtTime time,
    CourtTimeRow row,
    CourtTimeRow? chosenRow,
    List<ArenaBookingWaitlistEntry> waitlist,
    List<int> durations,
  ) {
    final court = row.court;
    final price = row.priceReais;
    final peakMinutes = row.peakMinMinutes;
    // Só oferece o atalho quando a duração mínima existe no seletor.
    final canSeeMinimum =
        peakMinutes != null && durations.contains(peakMinutes);
    return CourtSlotRow(
      key: Key('court-row-${court.id}'),
      row: row,
      subtitle: courtRowSubtitle(
        row,
        surface: _sentenceCase(courtSurfaceBadgeLabel(widget.arena, court)),
      ),
      selected: chosenRow?.court.id == court.id,
      priceLabel: price == null ? null : _money(price),
      onSelect: () => setState(() => _preferredCourtId = court.id),
      minimumActionLabel:
          canSeeMinimum ? 'Ver ${agendaDurationLabel(peakMinutes)}' : null,
      onSeeMinimum: canSeeMinimum
          ? () => setState(() {
                _durationMinutes = peakMinutes;
                _revealCourts = true;
              })
          : null,
      onWaitlist: row.canJoinWaitlist &&
          isOnCourtWaitlist(
            waitlist,
            arenaId: widget.arena.id,
            courtId: court.id,
            dateKey: calendarDateKey(_selectedDay),
            startTime: time.startTime,
            endTime: row.endTime,
          ),
      joiningWaitlist: _joiningCourtId == court.id,
      onJoinWaitlist: () => _joinWaitlist(time, row),
    );
  }

  /// Resumo da barra: a quadra, a duração e o preço; sem quadra livre no
  /// horário em foco, o motivo.
  String _barSubtitle(CourtTime? time, CourtTimeRow? chosenRow, int duration) {
    final durationLabel = agendaDurationLabel(duration);
    if (time == null) return durationLabel;
    if (chosenRow == null) {
      final peakMinutes = time.peakMinMinutes;
      return peakMinutes == null
          ? 'Sem quadra livre neste horário'
          : 'Reserva mínima de ${agendaDurationLabel(peakMinutes)} '
              'neste horário';
    }
    final price = chosenRow.priceReais;
    return capacitySelectionSummary(
      sportLabel: chosenRow.court.name,
      durationLabel: durationLabel,
      priceLabel: price == null ? null : _money(price),
    );
  }

  /// Preço da duração no cartão: "R$ 70", ou "desde R$ 70" quando há quadra
  /// mais cara.
  String? _durationPriceLabel(List<ArenaCourt> courts, int minutes) {
    final price = courtDurationPrice(
      courts: courts,
      arenaFallbackPerHourReais: widget.arena.pricePerHourReais,
      minutes: minutes,
    );
    if (price == null) return null;
    final label = _money(price.priceReais);
    return price.varies ? 'desde $label' : label;
  }
}

/// Reais sem centavos quando o valor é cheio ("R$ 70"); com centavos senão.
String _money(double value) =>
    value == value.roundToDouble() ? formatBRLWhole(value) : formatBRL(value);

/// "AREIA" → "Areia".
String? _sentenceCase(String? label) {
  final text = label?.trim() ?? '';
  if (text.isEmpty) return null;
  return text[0].toUpperCase() + text.substring(1).toLowerCase();
}

class _InfoLine extends StatelessWidget {
  const _InfoLine(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: context.themeColors.onSurfaceMuted,
            ),
      ),
    );
  }
}
