import '../../../arenas/domain/my_booking_item.dart';
import '../../../athlete_training/domain/athlete_training.dart';
import '../../../home_banners/domain/home_banner.dart';
import '../../../professor_mode/domain/professor_lesson_plans.dart';
import '../../../tournaments/domain/registration_progress_logic.dart';
import '../../../tournaments/domain/tournament_discovery_models.dart';
import '../../../tournaments/domain/tournament_listing_status.dart';
import '../athlete_home_competitions_logic.dart';
import '../athlete_home_now_logic.dart';
import '../athlete_home_pending_items.dart';
import 'home_pile_card.dart';
import 'home_pile_focus.dart';
import 'home_pile_session.dart';

/// Regras puras da pilha da Início: o que entra, em que ordem, e o que o
/// estado da sessão faz com ela.

/// A pilha na ordem natural, sem os gestos da sessão: Focus; reserva e treino
/// por início (a reserva urgente na frente); "Pra resolver" na ordem de
/// [buildHomePendingItems]; uma inscrição em andamento por cartão.
List<HomePileCard> buildHomePileCards({
  HomePileFocus? focus,
  MyBookingItem? booking,
  TrainingSession? training,
  LessonPlanView? trainingPlan,
  List<HomePendingItem> pending = const [],
  List<RegistrationProgress> registrations = const [],
  required DateTime now,
}) => [
  if (focus != null) HomePileFocusCard(focus),
  ..._nowCards(
    booking: booking == null ? null : HomePileBookingCard.of(booking, now: now),
    training: training == null
        ? null
        : HomePileTrainingCard.of(training, now: now, plan: trainingPlan),
  ),
  for (final item in pending) HomePilePendingCard(item),
  for (final progress in registrations) HomePileRegistrationCard(progress),
];

/// Diferente do carrossel ([orderHomeNowSlides]): aqui o treino de amanhã sem
/// resposta não passa à frente da reserva de hoje.
List<HomePileCard> _nowCards({
  required HomePileBookingCard? booking,
  required HomePileTrainingCard? training,
}) {
  final trainingFirst =
      booking != null &&
      training != null &&
      !booking.needsAction &&
      training.startsAt.isBefore(booking.startsAt);
  return trainingFirst ? [training, booking] : [?booking, ?training];
}

/// A pilha como o atleta vê: cientes saem, trazidos vêm para a frente e
/// adiados vão para o fim, na ordem em que foram adiados.
List<HomePileCard> applyHomePileSession(
  List<HomePileCard> cards,
  HomePileSession session,
) {
  final visible = {
    for (final card in cards)
      if (!isHomePileAcknowledged(card, session)) card.id: card,
  };
  final front = [for (final id in session.front) ?visible[id]];
  final deferred = [
    for (final mark in session.deferred)
      if (visible[mark.id] case final card? when _markHolds(mark, card)) card,
  ];
  final moved = {...front, ...deferred};
  return [
    ...front,
    for (final card in visible.values)
      if (!moved.contains(card)) card,
    ...deferred,
  ];
}

/// O atleta já deu ciência deste compromisso. Pendência nunca some por gesto:
/// só quando o dado sai do provider.
bool isHomePileAcknowledged(HomePileCard card, HomePileSession session) =>
    card.isAppointment &&
    session.acknowledged.any(
      (mark) => mark.id == card.id && _markHolds(mark, card),
    );

/// O gesto vale até o assunto passar a pedir algo novo: a mesa chamou, o
/// check-in abriu, o parceiro confirmou.
bool _markHolds(HomePileMark mark, HomePileCard card) =>
    !card.needsAction || mark.situation == card.situation;

/// Conta nova: nunca reservou (nem cancelada), nunca se inscreveu e não há
/// nada na pilha antes dos gestos. `null` = ainda não se sabe, então não é.
bool isHomePileNewAccount({
  required List<HomePileCard> naturalCards,
  required List<MyBookingItem>? bookings,
  required bool? hasRegistrations,
}) =>
    naturalCards.isEmpty &&
    bookings != null &&
    bookings.isEmpty &&
    hasRegistrations == false;

/// Os cartões da conta nova: reservar, o primeiro torneio e a novidade (se
/// houver uma publicada para o atleta).
List<HomePileCard> buildHomePileFirstSteps({
  required List<DiscoveryTournament> tournaments,
  required HomeBanner? news,
  required DateTime now,
}) => [
  const HomePileFirstReserveCard(),
  HomePileFirstTournamentCard(homePileFirstTournament(tournaments, now: now)),
  if (news != null) HomePileNewsCard(news),
];

/// O torneio mais próximo que aceita inscrição agora.
DiscoveryTournament? homePileFirstTournament(
  List<DiscoveryTournament> tournaments, {
  required DateTime now,
}) {
  final today = DateTime(now.year, now.month, now.day);
  final open = [
    for (final t in tournaments)
      if (canRegisterForTournament(t.status) &&
          !tournamentRegistrationNotYetOpen(t.registrationOpensAt, now: now) &&
          !t.startDate.isBefore(today))
        t,
  ];
  final next = pickAthleteHomeCompetitionsPreview(
    tournaments: open,
    leagues: const [],
    limit: 1,
    now: now,
  ).firstOrNull;
  return next is AthleteHomeTournamentItem ? next.tournament : null;
}

/// Treinos que estavam sem resposta em [before] e foram respondidos em
/// [after] ("Vou" no cartão, "Não vou" na folha ou na tela de Treinos): a
/// tela marca ciente e o cartão sai.
List<HomePileCard> homePileAnsweredTrainings(
  List<HomePileCard> before,
  List<HomePileCard> after,
) {
  final waiting = {
    for (final card in before)
      if (card is HomePileTrainingCard &&
          card.state == HomeTrainingHeroState.awaitsResponse)
        card.id,
  };
  return [
    for (final card in after)
      if (card is HomePileTrainingCard &&
          waiting.contains(card.id) &&
          (card.state == HomeTrainingHeroState.going ||
              card.state == HomeTrainingHeroState.notGoing))
        card,
  ];
}
