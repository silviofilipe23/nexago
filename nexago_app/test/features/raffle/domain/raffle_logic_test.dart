import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/raffle/application/raffle_actions.dart';
import 'package:nexago_app/features/raffle/domain/raffle.dart';
import 'package:nexago_app/features/raffle/domain/raffle_entry.dart';
import 'package:nexago_app/features/raffle/domain/raffle_logic.dart';
import 'package:nexago_app/features/raffle/infrastructure/callable_raffle_service.dart';

import '../support/raffle_fixtures.dart';

RaffleEligibility _checks(Map<String, bool?> met) => RaffleEligibility(
  checks: [
    for (final e in met.entries)
      RaffleRequirementCheck(requirementId: e.key, met: e.value),
  ],
  eligible: !met.values.contains(false),
);

void main() {
  group('raffleViewState', () {
    RaffleViewState stateOf(
      Raffle raffle, {
      RaffleEntry? entry,
      DateTime? now,
    }) => raffleViewState(
      raffle: raffle,
      entry: entry,
      uid: testUid,
      now: now ?? testNow,
    );

    test('aberto sem entrada: requisitos', () {
      expect(stateOf(raffleOf()), RaffleViewState.open);
    });

    test('aberto com entrada: participando', () {
      expect(
        stateOf(raffleOf(), entry: entryOf()),
        RaffleViewState.participating,
      );
    });

    test('prazo vencido ou fechado sem entrada: encerrado', () {
      expect(
        stateOf(raffleOf(), now: DateTime(2026, 12, 21)),
        RaffleViewState.closed,
      );
      expect(stateOf(raffleOf(status: 'closed')), RaffleViewState.closed);
      expect(
        stateOf(raffleOf(status: 'closed'), entry: entryOf()),
        RaffleViewState.participating,
      );
    });

    test('sorteado: ganhou só com prêmio que vale', () {
      final won = raffleOf(
        status: 'drawn',
        winners: [winnerMap(slot: 0, prizeId: 'p1', uid: testUid)],
      );
      final disqualified = raffleOf(
        status: 'drawn',
        winners: [
          winnerMap(
            slot: 0,
            prizeId: 'p1',
            uid: testUid,
            status: 'disqualified',
          ),
        ],
      );
      expect(stateOf(won, entry: entryOf()), RaffleViewState.won);
      expect(stateOf(disqualified, entry: entryOf()), RaffleViewState.drawn);
      expect(stateOf(raffleOf(status: 'drawn')), RaffleViewState.drawn);
    });

    test('cancelado vence tudo', () {
      expect(
        stateOf(raffleOf(status: 'cancelled'), entry: entryOf()),
        RaffleViewState.cancelled,
      );
    });
  });

  group('requisitos e Participar', () {
    final raffle = raffleOf(
      requirements: [
        requirementMap('a1', 'profile_complete'),
        requirementMap('a2', 'min_tournaments', min: 2),
        requirementMap('d1', 'follow', handle: '@dropshot'),
        requirementMap('d2', 'custom', text: 'Usar a camisa'),
      ],
    );

    test('conta automáticos, declarados e o @', () {
      expect(
        raffleMissingCount(
          raffle: raffle,
          eligibility: _checks({'a1': true, 'a2': false, 'd1': null}),
          declared: const {'d1'},
          instagramInput: '',
        ),
        3, // a2 + d2 + @
      );
      expect(
        raffleMissingCount(
          raffle: raffle,
          eligibility: _checks({'a1': true, 'a2': true}),
          declared: const {'d1', 'd2'},
          instagramInput: 'instagram.com/mari.bt/',
        ),
        0,
      );
    });

    test('canJoin exige checagem carregada e prazo aberto', () {
      bool canJoin(RaffleEligibility? eligibility, DateTime now) =>
          canJoinRaffle(
            raffle: raffle,
            eligibility: eligibility,
            declared: const {'d1', 'd2'},
            instagramInput: '@mari.bt',
            now: now,
          );
      final ok = _checks({'a1': true, 'a2': true});
      expect(canJoin(ok, testNow), isTrue);
      expect(canJoin(null, testNow), isFalse);
      expect(canJoin(ok, DateTime(2026, 12, 22)), isFalse);
      expect(canJoin(_checks({'a1': false, 'a2': true}), testNow), isFalse);
    });

    test('ação sugerida para o automático que falta', () {
      expect(
        raffleRequirementAction(RaffleRequirementKind.minTournaments),
        RaffleRequirementAction.findTournaments,
      );
      expect(
        raffleRequirementAction(RaffleRequirementKind.minBookings),
        RaffleRequirementAction.bookCourt,
      );
      expect(
        raffleRequirementAction(RaffleRequirementKind.profileComplete),
        RaffleRequirementAction.completeProfile,
      );
      expect(
        raffleRequirementAction(RaffleRequirementKind.accountBefore),
        RaffleRequirementAction.none,
      );
      // Sem gênero no cadastro: o atleta informa no perfil.
      expect(
        raffleRequirementAction(RaffleRequirementKind.gender),
        RaffleRequirementAction.editProfile,
      );
    });

    test('link do Abrir Instagram: post ou perfil', () {
      expect(
        raffleInstagramLink(raffle.declaredRequirements.first),
        'https://instagram.com/dropshot',
      );
      final comment = RaffleRequirement.fromMap(
        requirementMap('c', 'comment', url: 'https://instagram.com/p/x'),
      )!;
      expect(raffleInstagramLink(comment), 'https://instagram.com/p/x');
      expect(raffleInstagramLink(raffle.declaredRequirements.last), isNull);
    });
  });

  group('resultado e capa', () {
    test(
      'ganhadores por prêmio, na ordem dos prêmios, sem desclassificado',
      () {
        final raffle = raffleOf(
          status: 'drawn',
          winners: [
            winnerMap(slot: 0, prizeId: 'p2', publicName: 'Larissa C.'),
            winnerMap(slot: 1, prizeId: 'p1', publicName: 'Mariana S.'),
            winnerMap(slot: 2, prizeId: 'p2', status: 'disqualified'),
          ],
        );
        final results = raffleResultsByPrize(raffle);
        expect(results.map((r) => r.prize.id), ['p1', 'p2']);
        expect(results.last.winners.single.publicName, 'Larissa C.');
      },
    );

    test('capa, senão a primeira foto de prêmio', () {
      expect(raffleCoverImage(raffleOf(coverUrl: 'https://c')), 'https://c');
      expect(
        raffleCoverImage(
          raffleOf(
            prizes: [
              prizeMap(id: 'a'),
              prizeMap(id: 'b', imageUrl: 'https://b'),
            ],
          ),
        ),
        'https://b',
      );
      expect(raffleCoverImage(raffleOf()), isNull);
    });

    test('link de indicação com o refCode', () {
      expect(
        raffleReferralLink(raffleOf(), entryOf()),
        'https://atleta.nexago.com.br/sorteios/$testRaffleId?ref=MARI7Q',
      );
    });
  });

  test('lista: abertos (prazo mais perto) antes de encerrados e sorteados', () {
    Raffle make(String id, String status, DateTime closesAt) =>
        Raffle.fromMap(id, {...raffleMap(status: status, closesAt: closesAt)});
    final sorted = sortRafflesForList([
      make('drawn', 'drawn', DateTime(2026, 11, 1)),
      make('late', 'open', DateTime(2026, 12, 30)),
      make('closed', 'closed', DateTime(2026, 12, 5)),
      make('soon', 'open', DateTime(2026, 12, 15)),
    ]);
    expect(sorted.map((r) => r.id), ['soon', 'late', 'closed', 'drawn']);
  });

  group('recusa do joinRaffle', () {
    test(
      'failed-precondition com reason conhecido vira RaffleJoinException',
      () {
        final error = raffleJoinExceptionFrom(
          FirebaseFunctionsException(
            message: 'Você ainda não cumpre todos os requisitos.',
            code: 'failed-precondition',
            details: {
              'reason': 'requirements_unmet',
              'unmet': ['a2'],
            },
          ),
        );
        expect(error?.reason, RaffleJoinRejection.requirementsUnmet);
        expect(error?.unmetRequirementIds, ['a2']);
        expect(error?.message, 'Você ainda não cumpre todos os requisitos.');
      },
    );

    test('outros erros seguem para o friendlyErrorMessage', () {
      expect(
        raffleJoinExceptionFrom(
          FirebaseFunctionsException(message: 'x', code: 'internal'),
        ),
        isNull,
      );
    });

    test('ação traduz recusa e sucesso', () async {
      final service = FakeRaffleService(
        joinError: const RaffleJoinException(
          RaffleJoinRejection.closed,
          message: 'As inscrições deste sorteio já encerraram.',
        ),
      );
      final rejected = await RaffleActions(
        service,
      ).join(raffleId: testRaffleId, uid: testUid);
      expect(rejected.isError, isTrue);
      expect(rejected.rejection, RaffleJoinRejection.closed);

      service.joinError = null;
      final ok = await RaffleActions(
        service,
      ).join(raffleId: testRaffleId, uid: testUid, ref: 'AMIGO1');
      expect(ok.isError, isFalse);
      expect(ok.message, contains('0427'));
      expect(service.joins.last.ref, 'AMIGO1');
    });

    test('erro técnico nunca mostra o texto cru', () async {
      final service = FakeRaffleService(
        joinError: FirebaseFunctionsException(
          message: 'INTERNAL',
          code: 'internal',
        ),
      );
      final feedback = await RaffleActions(
        service,
      ).join(raffleId: testRaffleId, uid: testUid);
      expect(feedback.isError, isTrue);
      expect(
        feedback.message,
        startsWith('Não foi possível entrar no sorteio.'),
      );
      expect(feedback.message, isNot(contains('INTERNAL')));
    });
  });
}
