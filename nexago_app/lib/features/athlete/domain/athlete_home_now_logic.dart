import 'package:intl/intl.dart';

import '../../arenas/domain/my_booking_item.dart';
import '../../athlete_training/domain/athlete_training.dart';
import '../../athlete_training/domain/class_presence.dart';

/// Cards do "Agora" da Início: um por assunto, do mais urgente ao menos.
enum AthleteHomeNowSlide { focus, booking, training }

/// Situação da reserva no card grande do "Agora".
enum HomeBookingHeroStatus {
  confirmed,
  payAtArena,
  checkInOpen,
  pendingPayment,
  processing,
  other,
}

HomeBookingHeroStatus homeBookingHeroStatusOf(String rawStatus) =>
    switch (rawStatus.trim().toUpperCase()) {
      'CONFIRMED' || 'BOOKED' || 'ACTIVE' => HomeBookingHeroStatus.confirmed,
      'PAY_AT_ARENA' => HomeBookingHeroStatus.payAtArena,
      'CHECKIN_OPEN' => HomeBookingHeroStatus.checkInOpen,
      'PENDING_PAYMENT' => HomeBookingHeroStatus.pendingPayment,
      'PENDING' => HomeBookingHeroStatus.processing,
      _ => HomeBookingHeroStatus.other,
    };

/// Rótulo da situação ("Confirmada", "Check-in aberto"…).
String homeBookingStatusLabel(HomeBookingHeroStatus status) => switch (status) {
      HomeBookingHeroStatus.confirmed => 'Confirmada',
      HomeBookingHeroStatus.payAtArena => 'Pagar na arena',
      HomeBookingHeroStatus.checkInOpen => 'Check-in aberto',
      HomeBookingHeroStatus.pendingPayment => 'Pagamento pendente',
      HomeBookingHeroStatus.processing => 'Em processamento',
      HomeBookingHeroStatus.other => 'Reservada',
    };

/// Pede ação agora (check-in ou pagamento): passa à frente do treino.
bool homeBookingIsUrgent(MyBookingItem booking) =>
    switch (homeBookingHeroStatusOf(booking.rawStatus)) {
      HomeBookingHeroStatus.checkInOpen ||
      HomeBookingHeroStatus.pendingPayment ||
      HomeBookingHeroStatus.processing =>
        true,
      _ => false,
    };

/// Ordem dos cards do "Agora":
/// 1. Modo Focus (dia de torneio);
/// 2. reserva com check-in aberto ou pagamento pendente;
/// 3. treino esperando a presença;
/// 4. próxima reserva;
/// 5. próximo treino.
List<AthleteHomeNowSlide> orderHomeNowSlides({
  required bool hasFocus,
  required bool hasBooking,
  required bool bookingUrgent,
  required bool hasTraining,
  required bool trainingNeedsPresence,
}) {
  final bookingFirst =
      hasBooking && (bookingUrgent || !(hasTraining && trainingNeedsPresence));
  return [
    if (hasFocus) AthleteHomeNowSlide.focus,
    if (bookingFirst) AthleteHomeNowSlide.booking,
    if (hasTraining) AthleteHomeNowSlide.training,
    if (hasBooking && !bookingFirst) AthleteHomeNowSlide.booking,
  ];
}

/// Dia do card: "Hoje", "Amanhã", o dia da semana até 6 dias ("Terça") e,
/// depois disso, a data ("15 abr").
String homeNowDayLabel(DateTime day, DateTime now) {
  final diff = DateTime.utc(day.year, day.month, day.day)
      .difference(DateTime.utc(now.year, now.month, now.day))
      .inDays;
  if (diff == 0) return 'Hoje';
  if (diff == 1) return 'Amanhã';
  if (diff > 1 && diff < 7) {
    final weekday = DateFormat('EEEE', 'pt_BR').format(day).split('-').first;
    return weekday.isEmpty
        ? weekday
        : weekday[0].toUpperCase() + weekday.substring(1);
  }
  return DateFormat('d MMM', 'pt_BR').format(day).replaceAll('.', '');
}

/// "Amanhã · 07:00–08:30".
String homeBookingWhenLabel(
    MyBookingItem booking, DateTime start, DateTime now) {
  final end = booking.endTime.trim();
  final time = end.isEmpty ? booking.startTime : '${booking.startTime}–$end';
  return '${homeNowDayLabel(start, now)} · $time';
}

/// O assunto de um card no "Depois:" ("reserva amanhã 07:00").
String homeNowTeaser(String kind, DateTime when, DateTime now, {String? time}) {
  final day = homeNowDayLabel(when, now);
  final lowerDay = day[0].toLowerCase() + day.substring(1);
  return time == null || time.isEmpty
      ? '$kind $lowerDay'
      : '$kind $lowerDay $time';
}

/// "Depois: reserva amanhã 07:00 · treino terça" com o que vem depois do
/// card da vez; `null` no último card.
String? homeNowLaterLine(List<String> teasers, int current) {
  if (current + 1 >= teasers.length) return null;
  return 'Depois: ${teasers.sublist(current + 1).join(' · ')}';
}

/// Situação do próximo treino no card grande do "Agora".
enum HomeTrainingHeroState {
  /// Check-in aberto (60 min antes até o fim da aula).
  checkIn,
  checkedIn,

  /// Aula da turma sem resposta: "Vou" / "Não vou".
  awaitsResponse,
  going,
  notGoing,

  /// Particular ou experimental esperando o professor ou o CT.
  awaitingConfirmation,
  scheduled,
}

HomeTrainingHeroState homeTrainingHeroStateOf(TrainingSession t, DateTime now) {
  if (trainingCheckedIn(t)) return HomeTrainingHeroState.checkedIn;
  if (trainingCanCheckIn(t, now)) return HomeTrainingHeroState.checkIn;
  if (trainingCanRespond(t, now)) {
    return switch (trainingRsvp(t)) {
      ClassRsvp.going => HomeTrainingHeroState.going,
      ClassRsvp.notGoing => HomeTrainingHeroState.notGoing,
      null => HomeTrainingHeroState.awaitsResponse,
    };
  }
  if (t.state == TrainingState.awaitingProfessor ||
      t.state == TrainingState.awaitingCenter) {
    return HomeTrainingHeroState.awaitingConfirmation;
  }
  return HomeTrainingHeroState.scheduled;
}

/// Pede a presença do atleta agora: passa à frente da próxima reserva.
bool homeTrainingNeedsPresence(TrainingSession t, DateTime now) =>
    trainingAwaitsResponse(t, now) || trainingCanCheckIn(t, now);

/// Linha de cima do card ("Próximo treino · turma", "Aula particular").
String homeTrainingEyebrow(TrainingSession t) => switch (trainingTypeLabel(t)) {
      'Particular' => 'Aula particular',
      'Dupla' => 'Aula em dupla',
      'Reposição' => 'Reposição · turma',
      'Experimental' => 'Aula experimental',
      _ => 'Próximo treino · turma',
    };
