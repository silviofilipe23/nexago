import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/athlete/domain/athlete_home_pending_items.dart';
import 'package:nexago_app/features/athlete/domain/home_pile/home_pile_card.dart';
import 'package:nexago_app/features/athlete/domain/home_pile/home_pile_logic.dart';
import 'package:nexago_app/features/athlete/domain/home_pile/home_pile_session.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';

import 'home_pile_test_support.dart';

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  group('ordem da pilha', () {
    test('reserva de hoje vem antes do treino de amanhã sem resposta', () {
      final cards = buildHomePileCards(
        booking: pileBooking(),
        training: pileTraining(),
        now: pileNow,
      );

      expect(idsOf(cards), ['booking:b1', 'training:arenaClass:s1']);
    });

    test('treino que começa antes vem antes da reserva', () {
      final cards = buildHomePileCards(
        booking: pileBooking(date: '2026-12-26'),
        training: pileTraining(rsvp: 'going'),
        now: pileNow,
      );

      expect(idsOf(cards), ['training:arenaClass:s1', 'booking:b1']);
    });

    test('reserva urgente passa à frente do treino mais cedo', () {
      final cards = buildHomePileCards(
        booking: pileBooking(date: '2026-12-26', status: 'PENDING_PAYMENT'),
        training: pileTraining(),
        now: pileNow,
      );

      expect(idsOf(cards).first, 'booking:b1');
    });

    test('Focus, agora, pra resolver e inscrições, nessa ordem', () {
      final cards = buildHomePileCards(
        focus: pileFocus(),
        booking: pileBooking(status: 'CHECKIN_OPEN'),
        training: pileTraining(),
        pending: [
          pilePending(HomePendingKind.overdueCharges, id: 'charges'),
          pilePending(HomePendingKind.tournamentReview, id: 'review-t9'),
        ],
        registrations: [
          pileRegistration(),
          pileRegistration(id: 'r2'),
        ],
        now: pileNow,
      );

      expect(idsOf(cards), [
        'focus:t1',
        'booking:b1',
        'training:arenaClass:s1',
        'pending:charges',
        'pending:review-t9',
        'registration:r1',
        'registration:r2',
      ]);
    });

    test('convite da reserva não divide id com a reserva', () {
      final cards = buildHomePileCards(
        booking: pileBooking(id: 'x'),
        pending: [pilePending(HomePendingKind.bookingInvite, id: 'booking-x')],
        now: pileNow,
      );

      expect(idsOf(cards).toSet(), hasLength(2));
    });
  });

  group('estado da sessão', () {
    final booking = pileBookingCard();
    final training = pileTrainingCard(pileTraining(rsvp: 'going'));
    final charge = HomePilePendingCard(
      pilePending(HomePendingKind.overdueCharges, id: 'charges'),
    );
    final cards = <HomePileCard>[booking, training, charge];

    test('sem gesto a ordem é a natural', () {
      expect(applyHomePileSession(cards, const HomePileSession()), cards);
    });

    test('adiados vão para o fim na ordem em que foram adiados', () {
      final session = const HomePileSession().defer(booking).defer(training);

      expect(idsOf(applyHomePileSession(cards, session)), [
        charge.id,
        booking.id,
        training.id,
      ]);
    });

    test('adiar de novo manda para o fim da fila dos adiados', () {
      final session = const HomePileSession()
          .defer(booking)
          .defer(training)
          .defer(charge)
          .defer(booking);

      expect(idsOf(applyHomePileSession(cards, session)), [
        training.id,
        charge.id,
        booking.id,
      ]);
    });

    test('ciente sai da pilha', () {
      final session = const HomePileSession().acknowledge(booking);

      expect(idsOf(applyHomePileSession(cards, session)), [
        training.id,
        charge.id,
      ]);
    });

    test('pendência não some com ciente: só quando o dado some', () {
      final session = const HomePileSession().acknowledge(charge);

      expect(applyHomePileSession(cards, session), contains(charge));
    });

    test('trazer para a frente vale para adiado e desfaz o ciente', () {
      final session = const HomePileSession()
          .defer(training)
          .acknowledge(booking)
          .bringToFront(training.id)
          .bringToFront(booking.id);

      expect(idsOf(applyHomePileSession(cards, session)), [
        booking.id,
        training.id,
        charge.id,
      ]);
    });

    test('adiar o cartão trazido para a frente manda ele para trás', () {
      final session = const HomePileSession()
          .bringToFront(charge.id)
          .defer(charge);

      expect(idsOf(applyHomePileSession(cards, session)), [
        booking.id,
        training.id,
        charge.id,
      ]);
    });

    test('reserva ciente volta quando o check-in abre', () {
      final session = const HomePileSession().acknowledge(booking);
      final open = pileBookingCard(pileBooking(status: 'CHECKIN_OPEN'));

      expect(applyHomePileSession([open], session), [open]);
    });

    test('Focus adiado volta para a frente quando a mesa chama', () {
      final waiting = HomePileFocusCard(pileFocus(match: pileMatch()));
      final called = HomePileFocusCard(
        pileFocus(match: pileMatch(queueStatus: 'on_court')),
      );
      final session = const HomePileSession().defer(waiting);

      expect(applyHomePileSession([waiting, charge], session).last, waiting);
      expect(applyHomePileSession([called, charge], session).first, called);
    });

    test('treino respondido "Vou" segue ciente depois que o dado chega', () {
      final waiting = pileTrainingCard();
      final session = const HomePileSession().acknowledge(waiting);

      expect(applyHomePileSession([waiting], session), isEmpty);
      expect(applyHomePileSession([training], session), isEmpty);
    });

    test('inscrição adiada volta ao lugar quando muda de passo', () {
      final team = HomePileRegistrationCard(pileRegistration(current: 'Dupla'));
      final payment = HomePileRegistrationCard(pileRegistration());
      final session = const HomePileSession().defer(team);

      expect(applyHomePileSession([payment, charge], session).first, payment);
    });

    test('gesto em cartão que já saiu não atrapalha', () {
      final session = const HomePileSession()
          .bringToFront('sumiu')
          .defer(training);

      expect(applyHomePileSession([booking], session), [booking]);
    });
  });

  group('conta nova', () {
    bool isNew({
      List<HomePileCard> cards = const [],
      bool bookings = false,
      bool registrations = false,
    }) => isHomePileNewAccount(
      naturalCards: cards,
      bookings: bookings ? [pileBooking(status: 'CANCELED')] : const [],
      hasRegistrations: registrations,
    );

    test('sem reserva, sem inscrição e sem nada na pilha', () {
      expect(isNew(), isTrue);
    });

    test('já reservou (mesmo cancelada) ou já se inscreveu não é nova', () {
      expect(isNew(bookings: true), isFalse);
      expect(isNew(registrations: true), isFalse);
    });

    test('com algo na pilha não é nova', () {
      expect(isNew(cards: [pileTrainingCard()]), isFalse);
    });

    test('sem saber as reservas ou inscrições não decide', () {
      expect(
        isHomePileNewAccount(
          naturalCards: const [],
          bookings: null,
          hasRegistrations: false,
        ),
        isFalse,
      );
      expect(
        isHomePileNewAccount(
          naturalCards: const [],
          bookings: const [],
          hasRegistrations: null,
        ),
        isFalse,
      );
    });
  });

  group('primeiros passos', () {
    test('reservar, torneio e novidade', () {
      final steps = buildHomePileFirstSteps(
        tournaments: [pileTournament()],
        news: pileNews(),
        now: pileNow,
      );

      expect(idsOf(steps), [
        'first:reserve',
        'first:tournament',
        'first:news:n1',
      ]);
      expect(steps[1].summary, 'Open de Verão');
    });

    test('sem novidade publicada são dois; sem torneio aberto, o genérico', () {
      final steps = buildHomePileFirstSteps(
        tournaments: const [],
        news: null,
        now: pileNow,
      );

      expect(steps, hasLength(2));
      expect((steps.last as HomePileFirstTournamentCard).tournament, isNull);
    });

    test('escolhe o próximo torneio que aceita inscrição agora', () {
      final step = homePileFirstTournament([
        pileTournament(id: 'passou', startDate: DateTime(2026, 12, 1)),
        pileTournament(id: 'longe', startDate: DateTime(2027, 3, 1)),
        pileTournament(
          id: 'fechado',
          startDate: DateTime(2026, 12, 26),
          status: TournamentListingStatus.bracketsReady,
        ),
        pileTournament(
          id: 'abre-depois',
          startDate: DateTime(2026, 12, 27),
          registrationOpensAt: DateTime(2026, 12, 25),
        ),
        pileTournament(id: 'perto'),
      ], now: pileNow);

      expect(step?.id, 'perto');
    });
  });

  group('treino respondido fora do gesto', () {
    test('avisa só o que passou de sem resposta para respondido', () {
      final before = [pileTrainingCard(), pileBookingCard()];
      final after = [
        pileTrainingCard(pileTraining(rsvp: 'not_going')),
        pileBookingCard(),
      ];

      expect(homePileAnsweredTrainings(before, after), [after.first]);
      expect(homePileAnsweredTrainings(after, after), isEmpty);
      expect(homePileAnsweredTrainings(const [], after), isEmpty);
    });
  });
}
