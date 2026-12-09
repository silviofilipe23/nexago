import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';

import '../../../core/formatting/app_currency_format.dart';
import '../../../core/formatting/app_date_format.dart';
import '../../../core/router/routes.dart';
import '../../../core/ui/app_status_views.dart';
import '../../athlete/domain/athlete_profile_providers.dart';
import '../domain/arena_booking_confirm_args.dart';
import '../domain/arena_court.dart';
import '../domain/arena_detail_agenda_labels.dart';
import '../domain/arena_detail_agenda_logic.dart';
import '../domain/arena_list_item.dart';
import '../domain/arena_sport_codes.dart';
import '../domain/capacity_slots_logic.dart';
import '../domain/slot_vacancy_alert.dart';
import '../domain/slot_vacancy_alerts_provider.dart';
import '../domain/slots_page_logic.dart';
import '../domain/slots_providers.dart';
import 'slot_time_alert_toggle.dart';
import 'widgets/arena_detail/arena_detail_agenda_controls.dart';
import 'widgets/arena_detail/arena_detail_agenda_time_alert.dart';
import 'widgets/slots/capacity_slots_widgets.dart';

/// Escolha de horário numa arena "a arena define a quadra": dia, esporte,
/// duração (com o preço) e horário, sem quadra. Desenho do canvas R1; ver
/// também `docs/product/reservas-por-capacidade.md`.
class CapacitySlotsView extends ConsumerStatefulWidget {
  const CapacitySlotsView({
    super.key,
    required this.arena,
    this.initialDate,
    this.onBack,
    this.onChooseCourt,
    this.initialSport,
  });

  final ArenaListItem arena;

  /// Esporte já escolhido (ex.: linha do esporte no perfil da arena). Fora
  /// dos reserváveis, vale o padrão (principal do atleta ou o primeiro).
  final String? initialSport;
  final DateTime? initialDate;
  final VoidCallback? onBack;

  /// Modo misto (`allowCourtChoice`): o atleta prefere escolher a quadra.
  final VoidCallback? onChooseCourt;

  @override
  ConsumerState<CapacitySlotsView> createState() => _CapacitySlotsViewState();
}

class _CapacitySlotsViewState extends ConsumerState<CapacitySlotsView> {
  static const _calendarDays = 21;
  static const _sidePadding = 16.0;
  static const _sectionGap = 14.0;

  late DateTime _selectedDay;
  String? _sport;
  int? _durationMinutes;
  String? _selectedStart;

  /// Horário lotado tocado: o do "Avise-me se abrir vaga às HH:MM".
  String? _watchStart;
  bool _alertLoading = false;

  @override
  void initState() {
    super.initState();
    _selectedDay = slotDayOnly(widget.initialDate ?? DateTime.now());
    _sport = bookingSportCode(widget.initialSport);
  }

  void _clearPick() {
    _selectedStart = null;
    _watchStart = null;
  }

  /// Livre: escolhe para reservar. Lotado: mostra o aviso daquele horário.
  /// Um foco por vez; tocar de novo desfaz.
  void _toggleTime(CapacityTime time) => setState(() {
        if (time.isFull) {
          _watchStart = _watchStart == time.startTime ? null : time.startTime;
          _selectedStart = null;
        } else {
          _selectedStart =
              _selectedStart == time.startTime ? null : time.startTime;
          _watchStart = null;
        }
      });

  void _back() {
    final onBack = widget.onBack;
    if (onBack != null) {
      onBack();
    } else if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.discover);
    }
  }

  void _goToConfirm(String sport, CapacityTime time, double price) {
    context.pushNamed(
      AppRouteNames.arenaBookingConfirm,
      pathParameters: {'arenaId': widget.arena.id},
      extra: ArenaBookingConfirmArgs(
        arenaId: widget.arena.id,
        arenaName: widget.arena.name,
        courtId: '',
        courtName: '',
        courtSubtitle: courtSportLabel(sport),
        date: _selectedDay,
        startTime: time.startTime,
        endTime: time.endTime,
        amountReais: price,
        selectedSlotStartTimes: time.slotStartTimes,
        capacity: true,
        sport: sport,
      ),
    );
  }

  Future<void> _toggleAlert(
    CapacityTime time,
    List<ArenaCourt> candidates,
    List<SlotVacancyAlert> dayAlerts,
  ) async {
    setState(() => _alertLoading = true);
    try {
      await toggleSlotTimeAlert(
        context,
        ref,
        arenaId: widget.arena.id,
        arenaName: widget.arena.name,
        day: _selectedDay,
        startTime: time.startTime,
        endTime: time.endTime,
        courtNames: {for (final c in candidates) c.id: c.name},
        dayAlerts: dayAlerts,
      );
    } finally {
      if (mounted) setState(() => _alertLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final arena = widget.arena;
    final allocation = arena.bookingAllocation;
    final now = DateTime.now();
    final today = slotDayOnly(now);
    final courtsAsync = ref.watch(courtsStreamProvider(arena.id));
    final slotsAsync = ref.watch(
      arenaDaySlotsProvider((arenaId: arena.id, day: _selectedDay)),
    );
    final courts = courtsAsync.valueOrNull ?? const <ArenaCourt>[];
    final primarySport = ref.watch(
      athleteProfileProvider.select(
        (p) => p.valueOrNull?.primarySportFirestoreId,
      ),
    );
    // O principal do atleta vem na frente e já selecionado.
    final sports = capacitySportsForAthlete(
      capacitySports(allocation, courts),
      primarySport,
    );
    final sport = (_sport != null && sports.contains(_sport))
        ? _sport
        : (sports.isNotEmpty ? sports.first : null);
    final candidates = sport == null
        ? const <ArenaCourt>[]
        : capacityCandidateCourts(allocation, courts, sport);
    final durations = capacityDurationOptions(candidates);
    final chosenDuration = _durationMinutes;
    final duration =
        (chosenDuration != null && durations.contains(chosenDuration))
            ? chosenDuration
            : (durations.isNotEmpty ? durations.first : 60);
    final loading = courtsAsync.isLoading || slotsAsync.isLoading;
    final times = loading || sport == null
        ? const <CapacityTime>[]
        : buildCapacityTimes(
            daySlots: slotsAsync.valueOrNull ?? const [],
            candidates: candidates,
            durationMinutes: duration,
            day: _selectedDay,
            now: now,
          );
    CapacityTime? selected;
    CapacityTime? watched;
    for (final t in times) {
      if (t.startTime == _selectedStart && !t.isFull) selected = t;
      if (t.startTime == _watchStart && t.isFull) watched = t;
    }
    final price =
        sport == null ? null : capacityPriceFor(allocation, sport, duration);
    final stripStart = computeSlotsDayStripStart(
      today: now,
      selectedDay: _selectedDay,
      daysCount: _calendarDays,
    );

    // Avisos do dia: só carrega quando há horário lotado para marcar.
    final dayAlerts = times.any((t) => t.isFull)
        ? ref
                .watch(slotVacancyDayAlertsProvider((
                  arenaId: arena.id,
                  dateKey: calendarDateKey(_selectedDay),
                )))
                .valueOrNull ??
            const <SlotVacancyAlert>[]
        : const <SlotVacancyAlert>[];
    final alertedStarts = activeAlertStartTimes(
      dayAlerts,
      {for (final c in candidates) c.id},
    );

    final dayLabel = agendaSelectionDayLabel(_selectedDay, today);
    final chosen = selected;
    final watchedTime = watched;
    final chosenPrice = price;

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
                    _clearPick();
                  }),
                ),
                Expanded(
                  child: ListView(
                    padding:
                        const EdgeInsets.only(top: _sectionGap, bottom: 16),
                    children: [
                      if (sports.isNotEmpty) ...[
                        ArenaDetailAgendaSportChips(
                          options: [
                            for (final s in sports)
                              AgendaSportOption(
                                value: s,
                                label: courtSportLabel(s),
                              ),
                          ],
                          selected: sport,
                          horizontalPadding: _sidePadding,
                          onSelected: (s) => setState(() {
                            _sport = s;
                            _clearPick();
                          }),
                        ),
                        const SizedBox(height: _sectionGap),
                      ],
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: _sidePadding,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (durations.length > 1) ...[
                              const CapacitySlotsSectionTitle('Duração'),
                              const SizedBox(height: 8),
                              CapacityDurationCards(
                                durations: durations,
                                selectedMinutes: duration,
                                priceLabelFor: (minutes) =>
                                    _priceLabel(sport, minutes),
                                onSelected: (m) => setState(() {
                                  _durationMinutes = m;
                                  _clearPick();
                                }),
                              ),
                              const SizedBox(height: _sectionGap),
                            ],
                            CapacitySlotsSectionTitle(
                              'Horários livres',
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
                            else if (sport == null)
                              const _EmptyLine(
                                'A arena ainda não abriu horários para reserva.',
                              )
                            else if (times.isEmpty)
                              const _EmptyLine(
                                'Sem horários neste dia. Escolha outro dia.',
                              )
                            else
                              CapacityTimesGrid(
                                times: times,
                                selectedStart: chosen?.startTime,
                                watchedStart: watchedTime?.startTime,
                                alertedStarts: alertedStarts,
                                onTimeTapped: _toggleTime,
                              ),
                            if (watchedTime != null) ...[
                              const SizedBox(height: 8),
                              ArenaDetailAgendaTimeAlertLink(
                                startTime: watchedTime.startTime,
                                active: alertedStarts
                                    .contains(watchedTime.startTime),
                                loading: _alertLoading,
                                onTap: () => _toggleAlert(
                                  watchedTime,
                                  candidates,
                                  dayAlerts,
                                ),
                              ),
                            ],
                            const SizedBox(height: _sectionGap),
                            const CapacitySlotsNote(),
                            if (widget.onChooseCourt != null)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton(
                                  onPressed: widget.onChooseCourt,
                                  style: TextButton.styleFrom(
                                    padding: EdgeInsets.zero,
                                    foregroundColor:
                                        context.themeColors.brandText,
                                  ),
                                  child: const Text(
                                    'Prefiro escolher a quadra',
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                CapacitySlotsBottomBar(
                  title: chosen == null
                      ? 'Escolha um horário'
                      : '$dayLabel · ${chosen.startTime}–${chosen.endTime}',
                  subtitle: sport == null
                      ? ''
                      : capacitySelectionSummary(
                          sportLabel: courtSportLabel(sport),
                          durationLabel: agendaDurationLabel(duration),
                          priceLabel: chosenPrice == null
                              ? null
                              : formatBRLWhole(chosenPrice),
                        ),
                  onContinue:
                      chosen == null || chosenPrice == null || sport == null
                          ? null
                          : () => _goToConfirm(sport, chosen, chosenPrice),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Preço de [minutes] no esporte escolhido, pronto para o cartão.
  String? _priceLabel(String? sport, int minutes) {
    if (sport == null) return null;
    final price = capacityPriceFor(
      widget.arena.bookingAllocation,
      sport,
      minutes,
    );
    return price == null ? null : formatBRLWhole(price);
  }
}

class _EmptyLine extends StatelessWidget {
  const _EmptyLine(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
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
