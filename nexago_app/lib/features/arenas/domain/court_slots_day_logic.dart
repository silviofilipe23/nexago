import 'arena_court.dart';
import 'arena_slot.dart';
import 'slot_vacancy_alert.dart';
import 'slots_page_logic.dart';

/// Dia inteiro na tela "Reservar horário" com escolha de quadra (canvas Q2):
/// quando nenhuma quadra tem vaga, a tela traz as sugestões (próximo dia,
/// arenas perto) e o "Avisar quando liberar" do dia.

/// Situação do dia somando todas as quadras que aceitam reserva.
enum CourtDayAvailability {
  /// Tem pelo menos um horário livre.
  open,

  /// Tem grade, mas nenhum horário livre daqui para frente.
  fullyBooked,

  /// A arena não abriu horários para o dia.
  noSchedule,
}

/// Situação do dia em [courts]: lotado e sem grade seguem a mesma regra da
/// tela por quadra ([isDayWithoutSchedule], [isDayFullyBooked]).
CourtDayAvailability courtDayAvailability({
  required List<ArenaSlot> daySlots,
  required List<ArenaCourt> courts,
  required DateTime day,
  required DateTime now,
}) {
  final ids = {for (final c in courts) c.id};
  final slots = daySlots.where((s) => ids.contains(s.courtId)).toList();
  if (isDayWithoutSchedule(slots)) return CourtDayAvailability.noSchedule;
  if (isDayFullyBooked(slots, day, now: now)) {
    return CourtDayAvailability.fullyBooked;
  }
  return CourtDayAvailability.open;
}

/// Primeiro horário livre de [courts] depois de [after]: o mais cedo do dia
/// mais próximo (empate de horário: quadra pelo nome).
ArenaSlot? firstFreeCourtSlotAfter({
  required List<ArenaSlot> slots,
  required List<ArenaCourt> courts,
  required DateTime after,
  required DateTime now,
}) {
  final names = {for (final c in courts) c.id: c.name};
  final anchor = slotDayOnly(after);
  final free = slots.where((s) {
    if (!names.containsKey(s.courtId) || !s.isAvailable) return false;
    final day = slotDayOnly(s.date);
    if (!day.isAfter(anchor)) return false;
    return !isPastBookableSlot(selectedDay: day, slot: s, now: now);
  }).toList()
    ..sort((a, b) {
      final byDay = slotDayOnly(a.date).compareTo(slotDayOnly(b.date));
      if (byDay != 0) return byDay;
      final byTime = slotStartMinutes(a.startTime)
          .compareTo(slotStartMinutes(b.startTime));
      if (byTime != 0) return byTime;
      return (names[a.courtId] ?? '').compareTo(names[b.courtId] ?? '');
    });
  return free.isEmpty ? null : free.first;
}

/// Título do bloco do dia: "Sábado lotou." ou "Sem horários neste dia".
String courtDayBannerTitle(
  CourtDayAvailability availability, {
  required String lotouLabel,
}) =>
    availability == CourtDayAvailability.noSchedule
        ? 'Sem horários neste dia'
        : lotouLabel;

/// Texto do bloco do dia, com quantas alternativas há embaixo.
String courtDayBannerSubtitle(
  CourtDayAvailability availability, {
  required int alternativeCount,
}) {
  final base = availability == CourtDayAvailability.noSchedule
      ? 'A arena não abriu horários para este dia.'
      : 'Todas as quadras estão reservadas. Toque em um horário para entrar '
          'na lista de espera de uma quadra.';
  if (alternativeCount <= 0) return base;
  final alt = alternativeCount == 1
      ? '1 alternativa'
      : '$alternativeCount alternativas';
  return '$base Ou veja $alt abaixo.';
}

/// O aviso do dia vale para a arena: ligado quando toda quadra de [courts]
/// tem o aviso do dia inteiro (sem horário) ativo em [dateKey].
bool hasCourtDayAlerts(
  Iterable<SlotVacancyAlert> alerts, {
  required List<ArenaCourt> courts,
  required String dateKey,
}) {
  if (courts.isEmpty) return false;
  return courtsWithoutDayAlert(alerts, courts: courts, dateKey: dateKey)
      .isEmpty;
}

/// Quadras de [courts] ainda sem o aviso do dia inteiro em [dateKey].
List<ArenaCourt> courtsWithoutDayAlert(
  Iterable<SlotVacancyAlert> alerts, {
  required List<ArenaCourt> courts,
  required String dateKey,
}) {
  final covered = {
    for (final a in alerts)
      if (a.active && !a.isTimeAlert && a.dateKey == dateKey) a.courtId,
  };
  return [
    for (final c in courts)
      if (!covered.contains(c.id)) c,
  ];
}
