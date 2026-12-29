import 'package:nexago_app/features/arenas/domain/my_booking_item.dart';
import 'package:nexago_app/features/arenas/domain/my_booking_payment.dart';
import 'package:nexago_app/features/athlete/domain/agenda/class_agenda_entry.dart';
import 'package:nexago_app/features/athlete/domain/athlete_home_pending_items.dart';
import 'package:nexago_app/features/athlete/domain/home_pile/home_pile_card.dart';
import 'package:nexago_app/features/athlete/domain/home_pile/home_pile_focus.dart';
import 'package:nexago_app/features/athlete_billing/domain/athlete_billing.dart';
import 'package:nexago_app/features/athlete_training/domain/athlete_training.dart';
import 'package:nexago_app/features/home_banners/domain/home_banner.dart';
import 'package:nexago_app/features/tournaments/domain/athlete_tournament_day_logic.dart';
import 'package:nexago_app/features/tournaments/domain/registration_progress_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite.dart';

/// Quarta-feira, 23/12/2026, 17:40.
final pileNow = DateTime(2026, 12, 23, 17, 40);

MyBookingItem pileBooking({
  String id = 'b1',
  String date = '2026-12-23',
  String start = '19:00',
  String status = 'CONFIRMED',
  String? court = 'Quadra 2',
  double? amount,
}) => MyBookingItem(
  id: id,
  arenaName: 'Arena Pé na Areia',
  courtName: court,
  dateRaw: date,
  startTime: start,
  endTime: '20:00',
  rawStatus: status,
  amountReais: amount,
  paymentDisplay: const MyBookingPaymentDisplay(label: 'PIX'),
);

/// Aula da turma; o padrão é amanhã às 07:00, sem resposta.
TrainingSession pileTraining({
  String id = 's1',
  DateTime? startAt,
  String? rsvp,
  bool checkedIn = false,
}) {
  final start = startAt ?? DateTime(2026, 12, 24, 7);
  String two(int v) => v.toString().padLeft(2, '0');
  final date = '${start.year}-${two(start.month)}-${two(start.day)}';
  final end = start.add(const Duration(hours: 1));
  final entry = ClassAgendaEntry(
    sessionId: id,
    arenaId: 'a1',
    arenaName: 'CT Maré Alta',
    classId: 'k1',
    className: 'Treino de ataque',
    teacherName: 'Renata',
    courtName: '',
    date: date,
    startTime: '${two(start.hour)}:${two(start.minute)}',
    endTime: '${two(end.hour)}:${two(end.minute)}',
    startAt: start.toUtc(),
    status: 'scheduled',
    role: 'student',
    kind: 'regular',
    myRsvp: rsvp,
    checkedIn: checkedIn,
  );
  return trainingFromClass(entry, pileNow)!;
}

TournamentMatch pileMatch({
  String id = 'm1',
  String status = 'scheduled',
  String queueStatus = 'waiting',
  String? court = '3',
  DateTime? time,
  String resultA = '',
}) => TournamentMatch(
  id: id,
  tournamentId: 't1',
  categoryId: 'c1',
  round: 1,
  matchType: 'group',
  poolId: 'A',
  teamAId: 'eu',
  teamBId: 'eles',
  status: status,
  resultA: resultA,
  resultB: '',
  isGroupMatch: true,
  matchNumber: 4,
  scheduleTime: time,
  courtName: court,
  queueStatus: queueStatus,
  teamADescription: 'Caio / Duda',
  teamBDescription: 'Téo / Guga',
);

HomePileFocus pileFocus({TournamentMatch? match}) => homePileFocusOf(
  target: const AthleteFocusHomeTarget(
    tournamentId: 't1',
    tournamentName: 'Open de Verão',
  ),
  match: match,
  cards: const [],
  myTeamIds: const {'eu'},
);

AthleteCharge pileCharge([
  String id = 'c1',
  double amount = 120,
  AthleteChargeState state = AthleteChargeState.overdue,
]) => AthleteCharge(
  id: id,
  kind: AthleteChargeKind.classes,
  title: 'Aulas',
  payee: 'CT Maré Alta',
  amountReais: amount,
  state: state,
  target: const ClassInvoiceTarget('https://example.com'),
);

TournamentPartnerInvite pilePartnerInvite({
  String id = 'i1',
  String inviterUid = 'u2',
  String status = 'pending',
}) => TournamentPartnerInvite(
  id: id,
  tournamentId: 't1',
  categoryId: 'c1',
  inviterUid: inviterUid,
  inviterName: 'Duda Farias',
  inviteeUid: inviterUid == 'me' ? 'u2' : 'me',
  inviteeName: 'Lia Prado',
  status: status,
  createdAt: pileNow,
  expiresAt: pileNow.add(const Duration(days: 2)),
);

HomePendingItem pilePending(
  HomePendingKind kind, {
  String id = 'p1',
  Object? source,
  String title = 'Título',
}) => HomePendingItem(
  kind: kind,
  id: id,
  title: title,
  subtitle: 'Apoio',
  source: source ?? Object(),
);

RegistrationProgress pileRegistration({
  String id = 'r1',
  bool canCancel = true,
  String current = 'Pagamento',
}) => RegistrationProgress(
  registrationId: id,
  tournamentId: 't1',
  categoryId: 'c1',
  tournamentName: 'Open de Verão',
  categoryName: 'Misto B',
  waitlist: false,
  steps: [
    const RegistrationProgressStep(
      label: 'Categoria',
      caption: 'Misto B',
      state: RegistrationStepState.done,
    ),
    RegistrationProgressStep(
      label: current,
      caption: '',
      state: RegistrationStepState.current,
    ),
  ],
  pendingLabel: 'Falta o pagamento',
  currentStep: 2,
  totalSteps: 2,
  paymentPending: true,
  canCancel: canCancel,
);

DiscoveryTournament pileTournament({
  String id = 't1',
  DateTime? startDate,
  TournamentListingStatus status = TournamentListingStatus.open,
  DateTime? registrationOpensAt,
}) => DiscoveryTournament(
  id: id,
  name: 'Open de Verão',
  location: 'Arena',
  city: 'Goiânia',
  dateLabel: '23 jan',
  startDate: startDate ?? DateTime(2027, 1, 23),
  categories: const [TournamentGenderCat.m],
  format: TournamentFormat.dupla,
  priceLabel: r'R$ 100',
  priceValue: 100,
  spotsLeft: 8,
  spotsTotal: 16,
  status: status,
  featured: false,
  enrolledCount: 0,
  liveMatchesNow: 0,
  registrationOpensAt: registrationOpensAt,
);

HomeBanner pileNews({bool dismissible = true, String ctaLabel = 'Abrir'}) =>
    HomeBanner(
      id: 'n1',
      format: HomeBannerFormat.carousel,
      title: 'Bora Jogar chegou',
      description: 'Ache parceiro pra jogar hoje.',
      ctaLabel: ctaLabel,
      destination: HomeBannerDestination.boraJogar,
      audience: HomeBannerAudience.all,
      dismissible: dismissible,
    );

HomePileBookingCard pileBookingCard([MyBookingItem? booking, DateTime? now]) =>
    HomePileBookingCard.of(booking ?? pileBooking(), now: now ?? pileNow);

HomePileTrainingCard pileTrainingCard([
  TrainingSession? training,
  DateTime? now,
]) => HomePileTrainingCard.of(training ?? pileTraining(), now: now ?? pileNow);

List<String> idsOf(Iterable<HomePileCard> cards) => [
  for (final c in cards) c.id,
];
