import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/athlete/domain/athlete_home_pending_items.dart';
import 'package:nexago_app/features/athlete/domain/home_pile/home_pile_actions.dart';
import 'package:nexago_app/features/athlete/domain/home_pile/home_pile_card.dart';
import 'package:nexago_app/features/professor_mode/domain/professor_lesson_plans.dart';

import 'home_pile_test_support.dart';

List<HomePileActionKind> _kinds(HomePileActions a) => [
  a.primary.kind,
  if (a.alternative != null) a.alternative!.kind,
  for (final s in a.secondary) s.kind,
];

HomePileActions _booking(String status, {bool canInvite = false}) =>
    homePileActions(
      pileBookingCard(pileBooking(status: status, amount: 80)),
      canInvite: canInvite,
    );

HomePileActions _pending(HomePendingKind kind, {Object? source}) =>
    homePileActions(HomePilePendingCard(pilePending(kind, source: source)));

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  group('reserva', () {
    test('confirmada com vaga: caminho, detalhes e convidar', () {
      expect(_kinds(_booking('CONFIRMED', canInvite: true)), [
        HomePileActionKind.directions,
        HomePileActionKind.bookingDetails,
        HomePileActionKind.inviteToBooking,
      ]);
    });

    test('confirmada sem vaga oferece o story', () {
      expect(
        _kinds(_booking('CONFIRMED')).last,
        HomePileActionKind.postBookingStory,
      );
    });

    test('pagamento e check-in tomam a ação principal', () {
      final pay = _booking('PENDING_PAYMENT').primary;
      expect(pay.kind, HomePileActionKind.payBooking);
      expect(pay.label, r'Pagar R$ 80');
      expect(
        _booking('CHECKIN_OPEN').primary.kind,
        HomePileActionKind.bookingCheckIn,
      );
    });

    test('só a reserva tranquila aceita "Já vi"', () {
      expect(_booking('CONFIRMED').acknowledge, isNotNull);
      expect(_booking('PENDING_PAYMENT').acknowledge, isNull);
    });
  });

  test('Modo Focus só fica para depois: nunca aceita "Já vi"', () {
    for (final match in [
      null,
      pileMatch(),
      pileMatch(queueStatus: 'on_court'),
    ]) {
      final actions = homePileActions(
        HomePileFocusCard(pileFocus(match: match)),
      );
      expect(actions.primary.kind, HomePileActionKind.openFocus);
      expect(actions.acknowledge, isNull);
      expect(actions.later.label, 'Depois');
    }
  });

  group('treino', () {
    test('sem resposta: Vou e Não vou lado a lado', () {
      final actions = homePileActions(pileTrainingCard());

      expect(actions.primary.kind, HomePileActionKind.trainingGoing);
      expect(actions.primary.effect, HomePileActionEffect.respondsInPlace);
      expect(actions.alternative?.kind, HomePileActionKind.trainingNotGoing);
      expect(actions.acknowledge, isNull);
    });

    test('check-in aberto', () {
      final actions = homePileActions(
        pileTrainingCard(pileTraining(), DateTime(2026, 12, 24, 6, 30)),
      );
      expect(actions.primary.kind, HomePileActionKind.trainingCheckIn);
    });

    test('avisou que não vai pode voltar atrás', () {
      final actions = homePileActions(
        pileTrainingCard(pileTraining(rsvp: 'not_going')),
      );
      expect(actions.primary.kind, HomePileActionKind.trainingGoing);
      expect(actions.alternative, isNull);
    });

    test('vai: plano da aula quando publicado, senão os treinos', () {
      final going = pileTraining(rsvp: 'going');
      const plan = LessonPlanView(
        id: 'v1',
        planId: 'p_session_s1',
        professorName: 'Renata',
        lessonTitle: 'Ataque',
        date: '2026-12-24',
      );

      expect(
        homePileActions(pileTrainingCard(going)).primary.kind,
        HomePileActionKind.openTrainings,
      );
      final withPlan = homePileActions(
        HomePileTrainingCard.of(going, now: pileNow, plan: plan),
      );
      expect(_kinds(withPlan), [
        HomePileActionKind.openLessonPlan,
        HomePileActionKind.openTrainings,
      ]);
    });
  });

  group('pra resolver', () {
    test('uma cobrança paga na hora; várias abrem a lista', () {
      final one = _pending(
        HomePendingKind.overdueCharges,
        source: [pileCharge()],
      );
      final two = _pending(
        HomePendingKind.overdueCharges,
        source: [pileCharge(), pileCharge('c2')],
      );

      expect(_kinds(one), [
        HomePileActionKind.payCharge,
        HomePileActionKind.openCharges,
      ]);
      expect(one.primary.label, contains('120,00'));
      expect(_kinds(two), [HomePileActionKind.openCharges]);
    });

    test('todo tipo tem ação principal que abre o fluxo de hoje', () {
      final kinds = {
        for (final kind in HomePendingKind.values)
          kind: _pending(
            kind,
            source: kind == HomePendingKind.overdueCharges
                ? [pileCharge()]
                : null,
          ).primary,
      };

      expect(
        kinds[HomePendingKind.partnerInviteReceived]?.kind,
        HomePileActionKind.openPartnerInvite,
      );
      expect(
        kinds[HomePendingKind.partnerInvitePayment]?.kind,
        HomePileActionKind.openInviteRegistration,
      );
      for (final action in kinds.values) {
        expect(action.effect, HomePileActionEffect.opens);
        expect(action.label, isNotEmpty);
      }
    });
  });

  test('inscrição só oferece cancelar quando dá', () {
    final can = homePileActions(HomePileRegistrationCard(pileRegistration()));
    final cannot = homePileActions(
      HomePileRegistrationCard(pileRegistration(canCancel: false)),
    );

    expect(_kinds(can), [
      HomePileActionKind.continueRegistration,
      HomePileActionKind.cancelRegistration,
    ]);
    expect(can.secondary.single.effect, HomePileActionEffect.asksFirst);
    expect(cannot.secondary, isEmpty);
  });

  test('primeiros passos', () {
    expect(_kinds(homePileActions(const HomePileFirstReserveCard())), [
      HomePileActionKind.reserveCourt,
      HomePileActionKind.findPartner,
    ]);
    expect(
      _kinds(homePileActions(HomePileFirstTournamentCard(pileTournament()))),
      [HomePileActionKind.openTournament, HomePileActionKind.browseTournaments],
    );
    expect(_kinds(homePileActions(const HomePileFirstTournamentCard(null))), [
      HomePileActionKind.browseTournaments,
    ]);
    expect(_kinds(homePileActions(HomePileNewsCard(pileNews()))), [
      HomePileActionKind.openNews,
      HomePileActionKind.dismissNews,
    ]);
    expect(
      _kinds(homePileActions(HomePileNewsCard(pileNews(dismissible: false)))),
      [HomePileActionKind.openNews],
    );
  });

  test('todo cartão pode ficar para depois', () {
    for (final card in <HomePileCard>[
      pileBookingCard(),
      HomePileFocusCard(pileFocus()),
      const HomePileFirstReserveCard(),
    ]) {
      expect(homePileActions(card).later.kind, HomePileActionKind.later);
    }
  });

  test('Focus chamado pela mesa troca o rótulo', () {
    final idle = homePileActions(HomePileFocusCard(pileFocus()));
    final called = homePileActions(
      HomePileFocusCard(pileFocus(match: pileMatch(queueStatus: 'on_court'))),
    );
    expect(idle.primary.label, 'Entrar no Modo Focus');
    expect(called.primary.label, 'Estou indo');
    expect(called.primary.kind, HomePileActionKind.openFocus);
  });
}
