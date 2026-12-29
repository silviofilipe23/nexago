import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/athlete/domain/athlete_home_focus_card_logic.dart';
import 'package:nexago_app/features/athlete/domain/athlete_home_pending_items.dart';
import 'package:nexago_app/features/athlete/domain/home_pile/home_pile_card.dart';
import 'package:nexago_app/features/athlete/domain/home_pile/home_pile_focus.dart';
import 'package:nexago_app/features/athlete/domain/home_pile/home_pile_upcoming.dart';
import 'package:nexago_app/features/athlete_training/domain/training_center.dart';
import 'package:nexago_app/features/tournaments/domain/athlete_tournament_day_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';

import 'home_pile_test_support.dart';

HomePileFocusCard _focusCard({
  String queue = 'waiting',
  String status = 'scheduled',
}) => HomePileFocusCard(
  pileFocus(
    match: pileMatch(
      queueStatus: queue,
      status: status,
      time: DateTime.utc(2026, 12, 23, 13, 20),
    ),
  ),
);

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  group('compromisso ou pendência', () {
    test('reserva tranquila é compromisso; com pagamento pendente, não', () {
      expect(pileBookingCard().isCommitment, isTrue);
      final pay = pileBookingCard(pileBooking(status: 'PENDING_PAYMENT'));
      expect(pay.isCommitment, isFalse);
      expect(pay.needsAction, isTrue);
      expect(pay.tone, HomePileTone.pending);
    });

    test('treino sem resposta é pendência; respondido, compromisso', () {
      expect(pileTrainingCard().isCommitment, isFalse);
      for (final rsvp in ['going', 'not_going']) {
        final card = pileTrainingCard(pileTraining(rsvp: rsvp));
        expect(card.isCommitment, isTrue, reason: rsvp);
      }
    });

    test('Focus é compromisso até a mesa chamar', () {
      expect(_focusCard().isCommitment, isTrue);
      expect(_focusCard().tone, HomePileTone.nexago);
      final called = _focusCard(queue: 'on_court');
      expect(called.isCommitment, isFalse);
      expect(called.tone, HomePileTone.alert);
    });

    test('o que está em "Pra resolver" e a inscrição são pendências', () {
      for (final kind in HomePendingKind.values) {
        final card = HomePilePendingCard(pilePending(kind));
        expect(card.isCommitment, isFalse, reason: kind.name);
        expect(card.label, isNotEmpty, reason: kind.name);
        expect(card.summary, isNotEmpty, reason: kind.name);
      }
      expect(
        HomePileRegistrationCard(pileRegistration()).isCommitment,
        isFalse,
      );
    });
  });

  group('rótulo e resumo da aba', () {
    test('reserva, treino, Focus e inscrição', () {
      expect(pileBookingCard().label, 'Reserva');
      expect(pileBookingCard().summary, 'hoje, 19:00');
      expect(pileTrainingCard().summary, 'amanhã, 07:00');
      expect(_focusCard().summary, 'Quadra 3, 10:20');
      expect(_focusCard(queue: 'on_court').summary, 'vá para a Quadra 3');
      expect(HomePileFocusCard(pileFocus()).summary, 'Open de Verão');
      expect(
        HomePileRegistrationCard(pileRegistration()).summary,
        'Open de Verão',
      );
    });

    test('cobranças: singular, plural e o total', () {
      final one = HomePilePendingCard(
        pilePending(HomePendingKind.overdueCharges, source: [pileCharge()]),
      );
      final two = HomePilePendingCard(
        pilePending(
          HomePendingKind.overdueCharges,
          source: [pileCharge(), pileCharge('c2', 80)],
        ),
      );

      expect(one.label, 'Cobrança vencida');
      expect(one.summary, contains('120,00'));
      expect(two.label, 'Cobranças vencidas');
      expect(two.summary, contains('200,00'));
    });

    test('convites mostram quem chamou', () {
      final partner = HomePilePendingCard(
        pilePending(
          HomePendingKind.partnerInviteReceived,
          source: pilePartnerInvite(),
        ),
      );
      final centers = HomePilePendingCard(
        pilePending(
          HomePendingKind.trainingCenterInvite,
          source: const [
            CenterInvite(centerId: 'c', studentId: 's', centerName: 'CT Sol'),
          ],
        ),
      );

      expect(partner.label, 'Convite de dupla');
      expect(partner.summary, 'Duda Farias');
      expect(centers.summary, 'CT Sol');
    });

    test('aula tarde da noite continua no dia dela', () {
      // 22:30 em São Paulo já é o dia seguinte em UTC.
      final late = pileTrainingCard(
        pileTraining(startAt: DateTime(2026, 12, 23, 22, 30)),
      );
      expect(late.summary, 'hoje, 22:30');
    });
  });

  group('Focus', () {
    const target = AthleteFocusHomeTarget(
      tournamentId: 't1',
      tournamentName: 'Open de Verão',
    );
    const mine = TournamentMatchCardTeamViewModel(
      displayName: 'Caio / Duda B.',
      players: [],
    );
    const theirs = TournamentMatchCardTeamViewModel(
      displayName: 'Téo / Guga M.',
      players: [],
    );

    test('usa a partida e os nomes mais frescos dos cards', () {
      final focus = homePileFocusOf(
        target: target,
        match: pileMatch(),
        cards: [
          TournamentMatchCardViewModel(
            match: pileMatch(status: 'in_progress'),
            teamA: mine,
            teamB: theirs,
          ),
        ],
        myTeamIds: const {'eu'},
      );

      expect(focus.mode, HomeFocusCardMode.live);
      expect(focus.myTeam?.displayName, 'Caio / Duda B.');
      expect(focus.opponent?.displayName, 'Téo / Guga M.');
    });

    test('sem os cards, cai na descrição da partida e acha o meu lado', () {
      final focus = homePileFocusOf(
        target: target,
        match: pileMatch(),
        cards: const [],
        myTeamIds: const {'eles'},
      );

      expect(focus.myTeam?.displayName, 'Téo / Guga');
      expect(focus.opponent?.displayName, 'Caio / Duda');
    });

    test('ponto marcado não muda o cartão; a chamada muda', () {
      final a = pileFocus(match: pileMatch(status: 'in_progress'));
      final b = pileFocus(
        match: pileMatch(status: 'in_progress', resultA: '14'),
      );
      expect(a, b);
      expect(
        pileFocus(match: pileMatch()),
        isNot(pileFocus(match: pileMatch(queueStatus: 'on_court'))),
      );
    });
  });

  group('próximos do "Tudo em dia"', () {
    test('compromissos cientes viram linhas por ordem de início', () {
      final rows = buildHomePileUpcoming([
        pileTrainingCard(pileTraining(rsvp: 'going')),
        pileBookingCard(),
      ]);

      expect([for (final r in rows) r.timeLabel], ['19:00', '07:00']);
      expect(rows.first.title, 'Arena Pé na Areia');
      expect(rows.first.subtitle, 'Hoje, Quadra 2');
      expect(rows.last.subtitle, 'Amanhã, você vai');
      expect(homePileUpcomingHeadline(rows), 'Próximo: hoje, 19:00');
    });

    test('quem avisou que não vai não tem linha', () {
      final rows = buildHomePileUpcoming([
        pileTrainingCard(pileTraining(rsvp: 'not_going')),
      ]);

      expect(rows, isEmpty);
      expect(homePileUpcomingHeadline(rows), 'Nada te esperando agora');
    });

    test('Focus ciente vira linha com a hora da partida, ou "Hoje"', () {
      final withTime = buildHomePileUpcoming([_focusCard()]).single;
      expect(withTime.timeLabel, '10:20');
      expect(withTime.title, 'Open de Verão');
      expect(withTime.subtitle, 'Hoje, Quadra 3');

      final waiting = buildHomePileUpcoming([HomePileFocusCard(pileFocus())]);
      expect(waiting.single.timeLabel, 'Hoje');
      expect(waiting.single.subtitle, 'Modo Focus');
      expect(homePileUpcomingHeadline(waiting), 'Próximo: hoje');
    });
  });
}
