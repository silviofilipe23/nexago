import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/athlete/domain/athlete_home_pending_items.dart';
import 'package:nexago_app/features/athlete/domain/booking_invite_model.dart';
import 'package:nexago_app/features/athlete_billing/domain/athlete_billing.dart';
import 'package:nexago_app/features/athlete_training/domain/training_center.dart';
import 'package:nexago_app/features/professor_mode/domain/professor_lesson_plans.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_partner_invite.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_review_models.dart';

final _now = DateTime(2026, 12, 18, 10);

AthleteCharge _charge(String id, double amount, {String payee = 'Arena Sol'}) =>
    AthleteCharge(
      id: id,
      kind: AthleteChargeKind.classes,
      title: 'Aulas',
      payee: payee,
      amountReais: amount,
      state: AthleteChargeState.overdue,
      target: const ClassInvoiceTarget('https://example.com'),
    );

BookingInvite _bookingInvite() => BookingInvite(
      id: 'b1',
      bookingId: 'bk1',
      arenaId: 'a1',
      arenaName: 'Arena Sol',
      courtName: 'Quadra 1',
      date: '2026-12-19',
      startTime: '19:00',
      endTime: '20:00',
      invitedByUid: 'u2',
      invitedByName: 'Pedro',
      status: 'pending',
      createdAt: _now,
      expiresAt: _now.add(const Duration(days: 1)),
    );

TournamentPartnerInvite _partnerInvite({
  required String id,
  String status = 'pending',
  String inviterUid = 'u3',
  String inviterName = 'Ana Souza',
  String inviteeUid = 'me',
  String inviteeName = 'João',
  Duration expiresIn = const Duration(days: 2),
}) =>
    TournamentPartnerInvite(
      id: id,
      tournamentId: 't1',
      categoryId: 'c1',
      inviterUid: inviterUid,
      inviterName: inviterName,
      inviteeUid: inviteeUid,
      inviteeName: inviteeName,
      status: status,
      createdAt: _now,
      expiresAt: _now.add(expiresIn),
    );

List<HomePendingItem> _build({
  List<AthleteCharge> charges = const [],
  List<BookingInvite> bookingInvites = const [],
  List<TournamentPartnerInvite> received = const [],
  List<TournamentReviewInvite> reviews = const [],
  List<TournamentPartnerInvite> ongoing = const [],
  List<CenterInvite> centerInvites = const [],
  LessonPlanView? feedback,
}) =>
    buildHomePendingItems(
      overdueCharges: charges,
      bookingInvites: bookingInvites,
      receivedPartnerInvites: received,
      pendingReviews: reviews,
      ongoingPartnerInvites: ongoing,
      currentUid: 'me',
      centerInvites: centerInvites,
      freshFeedback: feedback,
      now: _now,
    );

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  test('sem nada pendente a faixa fica vazia', () {
    expect(_build(), isEmpty);
  });

  test('uma cobrança vencida vira um card vermelho com "Pagar"', () {
    final items = _build(charges: [_charge('c1', 180)]);

    expect(items.single.kind, HomePendingKind.overdueCharges);
    expect(items.single.tone, HomePendingTone.overdue);
    expect(items.single.title, '1 cobrança vencida');
    expect(items.single.subtitle, contains('Arena Sol'));
    expect(items.single.actionLabel, 'Pagar');
  });

  test('várias cobranças vencidas viram um card só, com o total e "Ver"', () {
    final items = _build(charges: [_charge('c1', 100), _charge('c2', 80)]);

    expect(items, hasLength(1));
    expect(items.single.title, '2 cobranças vencidas');
    expect(items.single.subtitle, startsWith('R\$'));
    expect(items.single.subtitle, contains('180'));
    expect(items.single.actionLabel, 'Ver');
  });

  test(
      'a ordem é a de antes na Início: cobrança, convites, avaliação, '
      'enviados, CT e feedback', () {
    final items = _build(
      charges: [_charge('c1', 180)],
      bookingInvites: [_bookingInvite()],
      received: [_partnerInvite(id: 'in1')],
      reviews: [
        TournamentReviewInvite(
          tournamentId: 't9',
          tournamentName: 'Qualify seed',
          closesAt: DateTime(2026, 12, 25),
          status: TournamentReviewInviteStatus.pending,
        ),
      ],
      ongoing: [
        _partnerInvite(id: 'out1', inviterUid: 'me', inviteeName: 'Bia Lima'),
      ],
      centerInvites: const [
        CenterInvite(centerId: 'ct', studentId: 's', centerName: 'Beira Lago'),
      ],
      feedback: LessonPlanView(
        id: 'v1',
        planId: 'p1',
        professorName: 'Thiago Alves',
        lessonTitle: 'Saque',
        date: '2026-12-17',
        feedback: const LessonViewFeedback(text: 'Joelho bem melhor!'),
      ),
    );

    expect(items.map((i) => i.kind), [
      HomePendingKind.overdueCharges,
      HomePendingKind.bookingInvite,
      HomePendingKind.partnerInviteReceived,
      HomePendingKind.tournamentReview,
      HomePendingKind.partnerInviteWaiting,
      HomePendingKind.trainingCenterInvite,
      HomePendingKind.trainingFeedback,
    ]);
    expect(items[1].title, 'Pedro te chamou para jogar');
    expect(items[2].title, 'Ana Souza te chamou pra dupla');
    expect(items[2].subtitle, startsWith('Falta só você · vence em 2 dias'));
    expect(items[4].title, 'Aguardando Bia');
    expect(items[5].title, 'Convite do Beira Lago');
    expect(items[6].title, 'Feedback novo do Thiago');
    expect(items[6].tone, HomePendingTone.good);
  });

  test('convite enviado e aceito pede o pagamento da inscrição', () {
    final items = _build(
      ongoing: [
        _partnerInvite(
          id: 'out1',
          status: 'accepted',
          inviterUid: 'me',
          inviteeName: 'Bia Lima',
        ),
      ],
    );

    expect(items.single.kind, HomePendingKind.partnerInvitePayment);
    expect(items.single.title, 'Bia confirmou');
    expect(items.single.actionLabel, 'Pagar');
    expect(items.single.tone, HomePendingTone.pending);
  });

  test('convites enviados seguem o teto de três da Início', () {
    final items = _build(
      ongoing: [
        for (var i = 0; i < 5; i++)
          _partnerInvite(id: 'out$i', inviterUid: 'me', inviteeName: 'Bia'),
      ],
    );

    expect(items, hasLength(kHomeOngoingInvitesLimit));
  });

  test('vários convites de CT viram um card só', () {
    final items = _build(
      centerInvites: const [
        CenterInvite(centerId: 'a', studentId: 's', centerName: 'A'),
        CenterInvite(centerId: 'b', studentId: 's', centerName: 'B'),
      ],
    );

    expect(items.single.title, '2 convites de centros de treinamento');
  });
}
