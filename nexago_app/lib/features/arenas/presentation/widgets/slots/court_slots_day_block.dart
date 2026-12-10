import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/auth/auth_providers.dart';
import '../../../../../core/errors/friendly_error_message.dart';
import '../../../../../core/ui/app_snackbar.dart';
import '../../../domain/arena_court.dart';
import '../../../domain/arena_list_item.dart';
import '../../../domain/court_slots_day_logic.dart';
import '../../../domain/slot_vacancy_alert.dart';
import '../../../domain/slot_vacancy_alerts_provider.dart';
import '../../../domain/slots_suggestion_models.dart';
import '../../../domain/slots_suggestions_logic.dart';
import '../../../domain/slots_suggestions_providers.dart';
import 'slots_all_suggestions_sheet.dart';
import 'slots_fully_booked_banner.dart';
import 'slots_notify_when_available_card.dart';
import 'slots_suggestions_section.dart';
import 'slots_vacancy_topic_prompt.dart';

/// Dia lotado (ou sem grade) na arena inteira, embaixo dos horários: o aviso
/// do dia, as sugestões (próximo dia com quadra livre, arenas perto) e o
/// "Avisar quando liberar", que liga o aviso do dia em todas as quadras.
class CourtSlotsDayBlock extends ConsumerStatefulWidget {
  const CourtSlotsDayBlock({
    super.key,
    required this.arena,
    required this.courts,
    required this.day,
    required this.availability,
    required this.onSuggestionAction,
  });

  final ArenaListItem arena;

  /// Quadras que aceitam reserva; o aviso do dia vale para todas.
  final List<ArenaCourt> courts;
  final DateTime day;
  final CourtDayAvailability availability;
  final void Function(SlotsSuggestion suggestion) onSuggestionAction;

  @override
  ConsumerState<CourtSlotsDayBlock> createState() => _CourtSlotsDayBlockState();
}

class _CourtSlotsDayBlockState extends ConsumerState<CourtSlotsDayBlock> {
  bool _notifyLoading = false;

  String get _dateKey => SlotVacancyAlert.dateKeyFrom(widget.day);

  SlotVacancyAlertKey _keyFor(ArenaCourt court) => SlotVacancyAlertKey(
        arenaId: widget.arena.id,
        courtId: court.id,
        date: widget.day,
      );

  Future<void> _toggleDayAlert(
    List<SlotVacancyAlert> alerts, {
    required bool active,
  }) async {
    final user = ref.read(authServiceProvider).currentUser;
    if (user == null) {
      showAppSnackBar(context, 'Entre na conta para ativar alertas.');
      return;
    }
    final service = ref.read(slotVacancyAlertServiceProvider);

    setState(() => _notifyLoading = true);
    try {
      if (active) {
        await Future.wait([
          for (final court in widget.courts)
            service.unsubscribe(userId: user.uid, key: _keyFor(court)),
        ]);
        if (mounted) showAppSnackBar(context, 'Alerta desativado.');
        return;
      }

      await promptAvailableSlotsTopicIfOff(context, ref);
      final missing = courtsWithoutDayAlert(
        alerts,
        courts: widget.courts,
        dateKey: _dateKey,
      );
      await Future.wait([
        for (final court in missing)
          service.subscribe(
            userId: user.uid,
            key: _keyFor(court),
            arenaName: widget.arena.name,
            courtName: court.name,
          ),
      ]);
      if (mounted) {
        showAppSnackBar(
          context,
          'Você será avisado se abrir vaga em alguma quadra neste dia.',
        );
      }
    } on Exception catch (e) {
      if (mounted) {
        showAppSnackBar(
          context,
          friendlyErrorMessage(
            e,
            action: 'Não foi possível salvar o alerta',
            logReason: 'court_slots_day_alert',
          ),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _notifyLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final params = SlotsSuggestionsParams(
      arena: widget.arena,
      courtId: '',
      courtName: '',
      selectedDay: widget.day,
      enabled: true,
    );
    final suggestionsAsync =
        ref.watch(courtSlotsSmartSuggestionsProvider(params));
    final suggestions = suggestionsAsync.valueOrNull ?? const [];
    final alerts = ref
            .watch(
              slotVacancyDayAlertsProvider(
                (arenaId: widget.arena.id, dateKey: _dateKey),
              ),
            )
            .valueOrNull ??
        const <SlotVacancyAlert>[];
    final alertActive = hasCourtDayAlerts(
      alerts,
      courts: widget.courts,
      dateKey: _dateKey,
    );

    return Column(
      key: const Key('court-day-block'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SlotsFullyBookedBanner(
          title: courtDayBannerTitle(
            widget.availability,
            lotouLabel: weekdayLotouLabel(widget.day),
          ),
          subtitle: courtDayBannerSubtitle(
            widget.availability,
            alternativeCount: suggestions.length,
          ),
          margin: const EdgeInsets.only(bottom: 12),
        ),
        SlotsSuggestionsSection(
          suggestions: suggestions,
          loading: suggestionsAsync.isLoading,
          padding: EdgeInsets.zero,
          onSuggestionAction: widget.onSuggestionAction,
          onSeeAll: () => showSlotsAllSuggestionsSheet(
            context: context,
            suggestions: suggestions,
            onSuggestionAction: widget.onSuggestionAction,
          ),
        ),
        SlotsNotifyWhenAvailableCard(
          courtName: '',
          weekdayLabel: '',
          description: 'Te avisamos se alguém cancelar uma reserva neste '
              'dia, em qualquer quadra.',
          isActive: alertActive,
          isLoading: _notifyLoading,
          margin: const EdgeInsets.only(top: 8),
          onToggle: () => _toggleDayAlert(alerts, active: alertActive),
        ),
      ],
    );
  }
}
