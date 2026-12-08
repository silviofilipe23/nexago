import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/raffle/domain/raffle.dart';
import 'package:nexago_app/features/raffle/domain/raffle_entry.dart';
import 'package:nexago_app/features/raffle/domain/raffle_labels.dart';
import 'package:nexago_app/features/raffle/domain/raffle_logic.dart';
import 'package:nexago_app/features/raffle/infrastructure/callable_raffle_service.dart';

import '../support/raffle_fixtures.dart';

void main() {
  group('entryMode no doc', () {
    test('ausente é inscrição (comportamento de sempre)', () {
      final raffle = raffleOf();
      expect(raffle.entryMode, RaffleEntryMode.signup);
      expect(raffle.isEveryone, isFalse);
      expect(raffle.drawEntrantCount, isNull);
    });

    test('desconhecido também é inscrição', () {
      final raffle = Raffle.fromMap('x', {'entryMode': 'outro'});
      expect(raffle.entryMode, RaffleEntryMode.signup);
    });

    test('everyone: lê a modalidade e o total do drawProof', () {
      final raffle = raffleOf(
        entryMode: 'everyone',
        status: 'drawn',
        drawEntrantCount: 312,
      );
      expect(raffle.isEveryone, isTrue);
      expect(raffle.entrantCount, 0);
      expect(raffle.drawEntrantCount, 312);
    });

    test('ganhador sem número da sorte vira null; com número segue', () {
      final raffle = raffleOf(
        status: 'drawn',
        winners: [
          winnerMap(slot: 0, prizeId: 'p1', luckyNumber: null),
          winnerMap(slot: 1, prizeId: 'p2', luckyNumber: 42),
        ],
      );
      expect(raffle.winners.first.luckyNumber, isNull);
      expect(raffle.winners.last.luckyNumber, 42);
    });
  });

  group('RaffleEligibility.fromMap', () {
    test('everyone: modalidade, participating e o item app_installed', () {
      final eligibility = RaffleEligibility.fromMap(testUid, {
        'entryMode': 'everyone',
        'checks': [
          {'requirementId': 'a1', 'met': true, 'progress': null},
          {'requirementId': 'app_installed', 'met': false, 'progress': null},
        ],
        'eligible': false,
        'participating': false,
        'entry': null,
      });
      expect(eligibility.entryMode, RaffleEntryMode.everyone);
      expect(eligibility.participating, isFalse);
      expect(eligibility.entry, isNull);
      expect(eligibility.appInstalledCheck?.met, isFalse);
    });

    test('inscrição: participating do servidor', () {
      final eligibility = RaffleEligibility.fromMap(testUid, {
        'entryMode': 'signup',
        'checks': const <Object?>[],
        'eligible': true,
        'participating': true,
        'entry': {'luckyNumber': 7, 'refCode': 'ABC123'},
      });
      expect(eligibility.entryMode, RaffleEntryMode.signup);
      expect(eligibility.participating, isTrue);
      expect(eligibility.entry?.luckyNumber, 7);
      expect(eligibility.appInstalledCheck, isNull);
    });

    test(
      'servidor antigo sem os campos: inscrição e participa com entrada',
      () {
        final withEntry = RaffleEligibility.fromMap(testUid, {
          'checks': const <Object?>[],
          'eligible': true,
          'entry': {'luckyNumber': 7, 'refCode': 'ABC123'},
        });
        final without = RaffleEligibility.fromMap(testUid, {'eligible': true});
        expect(withEntry.entryMode, RaffleEntryMode.signup);
        expect(withEntry.participating, isTrue);
        expect(without.participating, isFalse);
      },
    );
  });

  group('raffleViewState no modo todo mundo', () {
    RaffleViewState stateOf(Raffle raffle, {DateTime? now}) => raffleViewState(
      raffle: raffle,
      entry: null,
      uid: testUid,
      now: now ?? testNow,
    );

    test('aberto, encerrado ou com prazo vencido: tela "todo mundo"', () {
      expect(
        stateOf(raffleOf(entryMode: 'everyone')),
        RaffleViewState.everyone,
      );
      expect(
        stateOf(raffleOf(entryMode: 'everyone', status: 'closed')),
        RaffleViewState.everyone,
      );
      expect(
        stateOf(raffleOf(entryMode: 'everyone'), now: DateTime(2026, 12, 25)),
        RaffleViewState.everyone,
      );
    });

    test('sorteado: ganhou pelo uid, sem entrada', () {
      final raffle = raffleOf(
        entryMode: 'everyone',
        status: 'drawn',
        winners: [
          winnerMap(slot: 0, prizeId: 'p1', uid: testUid, luckyNumber: null),
        ],
      );
      expect(stateOf(raffle), RaffleViewState.won);
    });

    test('cancelado vence a modalidade', () {
      expect(
        stateOf(raffleOf(entryMode: 'everyone', status: 'cancelled')),
        RaffleViewState.cancelled,
      );
    });

    test('inscrição sem entrada segue aberto', () {
      expect(stateOf(raffleOf()), RaffleViewState.open);
    });
  });

  group('o que falta para concorrer', () {
    final raffle = raffleOf(
      entryMode: 'everyone',
      requirements: [
        requirementMap('a1', 'profile_complete'),
        requirementMap('a2', 'sport', sports: ['beachTennis']),
      ],
    );

    test('concorrendo: nada falta', () {
      final eligibility = everyoneEligibility(
        requirements: {'a1': true, 'a2': true},
      );
      expect(raffleEveryoneMissingCount(raffle, eligibility), 0);
      expect(raffleEveryoneProfileIncomplete(eligibility), isFalse);
    });

    test('requisito e app contam', () {
      final eligibility = everyoneEligibility(
        requirements: {'a1': true, 'a2': false},
        appInstalled: false,
      );
      expect(raffleEveryoneMissingCount(raffle, eligibility), 2);
    });

    test('cumpre tudo mas não está na lista: cadastro não concluído', () {
      final eligibility = everyoneEligibility(
        requirements: {'a1': true, 'a2': true},
        participating: false,
      );
      expect(raffleEveryoneProfileIncomplete(eligibility), isTrue);
      expect(raffleEveryoneMissingCount(raffle, eligibility), 1);
    });
  });

  group('textos', () {
    test('modalidade na lista', () {
      expect(raffleEntryModeLabel(RaffleEntryMode.everyone), 'Todo mundo');
      expect(raffleEntryModeLabel(RaffleEntryMode.signup), 'Inscrição');
    });

    test('participação: antes e depois do sorteio; nada na inscrição', () {
      expect(
        raffleParticipationLabel(raffleOf(entryMode: 'everyone')),
        'Vale para todos',
      );
      expect(
        raffleParticipationLabel(
          raffleOf(
            entryMode: 'everyone',
            status: 'drawn',
            drawEntrantCount: 312,
          ),
        ),
        'Concorreram 312 atletas',
      );
      expect(
        raffleParticipationLabel(
          raffleOf(entryMode: 'everyone', status: 'drawn', drawEntrantCount: 1),
        ),
        'Concorreu 1 atleta',
      );
      expect(raffleParticipationLabel(raffleOf(status: 'drawn')), isNull);
    });

    test('recusa no_signup_needed vira frase em português', () {
      final error = raffleJoinExceptionFrom(
        FirebaseFunctionsException(
          message: 'x',
          code: 'failed-precondition',
          details: {'reason': 'no_signup_needed'},
        ),
      );
      expect(error?.reason, RaffleJoinRejection.noSignupNeeded);
      expect(
        error?.message,
        'Este sorteio vale para todos os atletas: não precisa se inscrever.',
      );
    });
  });
}
