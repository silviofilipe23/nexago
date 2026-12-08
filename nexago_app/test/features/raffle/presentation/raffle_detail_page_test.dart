import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/raffle/domain/raffle_entry.dart';
import 'package:nexago_app/features/raffle/presentation/raffle_detail_page.dart';
import 'package:nexago_app/features/raffle/presentation/raffle_list_page.dart';

import '../support/raffle_fixtures.dart';
import '../support/raffle_harness.dart';

final _requirements = [
  requirementMap('a1', 'profile_complete'),
  requirementMap('a2', 'min_tournaments', min: 2),
  requirementMap('d1', 'follow', handle: '@dropshotbrasil'),
];

RaffleEligibility _eligibility({required bool tournamentsMet}) =>
    RaffleEligibility(
      checks: [
        const RaffleRequirementCheck(requirementId: 'a1', met: true),
        RaffleRequirementCheck(
          requirementId: 'a2',
          met: tournamentsMet,
          progress: tournamentsMet ? null : '1 de 2 torneios',
        ),
        const RaffleRequirementCheck(requirementId: 'd1', met: null),
      ],
      eligible: tournamentsMet,
    );

void main() {
  testWidgets('aberto: mostra o que falta e o atalho para torneios', (
    tester,
  ) async {
    await pumpRaffleScreen(
      tester,
      page: const RaffleDetailPage(raffleId: testRaffleId),
      repository: FakeRaffleRepository(
        raffle: raffleOf(requirements: _requirements),
      ),
      service: FakeRaffleService(
        eligibilityResult: _eligibility(tournamentsMet: false),
      ),
    );

    expect(find.text('Kit Drop Shot de verão'), findsOneWidget);
    expect(find.byKey(const Key('raffle-prize-gallery')), findsOneWidget);
    expect(find.text('Raquete Conqueror 11.0'), findsOneWidget);
    expect(find.text('2 unidades'), findsOneWidget);
    expect(find.byKey(const Key('raffle-countdown')), findsOneWidget);
    expect(find.text('Ter cadastro completo no nexaGO'), findsOneWidget);
    expect(find.text('1 de 2 torneios'), findsOneWidget);
    expect(find.text('Ver torneios'), findsOneWidget);
    expect(find.text('Seguir @dropshotbrasil'), findsOneWidget);
    // a2 + d1 + @ do Instagram.
    expect(find.text('Faltam 3 requisitos'), findsOneWidget);
    expect(find.byKey(const Key('raffle-join')), findsNothing);
  });

  testWidgets('aberto: confirma, informa o @ e entra com o ref do link', (
    tester,
  ) async {
    final repository = FakeRaffleRepository(
      raffle: raffleOf(requirements: _requirements),
    );
    final service = FakeRaffleService(
      eligibilityResult: _eligibility(tournamentsMet: true),
      onJoin: () => repository.emitEntry(entryOf(tickets: 1)),
    );
    final opened = <String>[];
    await pumpRaffleScreen(
      tester,
      page: const RaffleDetailPage(raffleId: testRaffleId, refCode: 'AMIGO1'),
      repository: repository,
      service: service,
      openedLinks: opened,
    );

    expect(find.text('Faltam 2 requisitos'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('raffle-open-d1')));
    await tester.pump();
    expect(opened, ['https://instagram.com/dropshotbrasil']);

    await tester.tap(find.byKey(const ValueKey('raffle-declare-d1')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const Key('raffle-instagram-field')),
      'mari.bt',
    );
    await tester.pump();

    await tester.tap(find.byKey(const Key('raffle-join')));
    await tester.pumpAndSettle();

    final join = service.joins.single;
    expect(join.declared, ['d1']);
    expect(join.instagramHandle, '@mari.bt');
    expect(join.ref, 'AMIGO1');
    expect(find.textContaining('Seu número da sorte é 0427'), findsOneWidget);
    expect(find.byKey(const Key('raffle-lucky-number')), findsOneWidget);
  });

  testWidgets('participando: número, chances e link de convite', (
    tester,
  ) async {
    await pumpRaffleScreen(
      tester,
      page: const RaffleDetailPage(raffleId: testRaffleId),
      repository: FakeRaffleRepository(raffle: raffleOf(), entry: entryOf()),
      service: FakeRaffleService(),
    );

    expect(find.text('Você está participando'), findsOneWidget);
    expect(find.text('0427'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.textContaining('Ainda dá para ganhar mais 8.'), findsOneWidget);
    expect(
      find.textContaining('1 por participar + 2 de amigos'),
      findsOneWidget,
    );
    expect(
      find.text(
        'https://atleta.nexago.com.br/sorteios/$testRaffleId?ref=MARI7Q',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('raffle-join')), findsNothing);
  });

  testWidgets('sorteado: "Você ganhou!" e o resultado público', (tester) async {
    await pumpRaffleScreen(
      tester,
      page: const RaffleDetailPage(raffleId: testRaffleId),
      repository: FakeRaffleRepository(
        raffle: raffleOf(
          status: 'drawn',
          winners: [
            winnerMap(
              slot: 0,
              prizeId: 'p1',
              uid: testUid,
              publicName: 'Mariana S.',
              luckyNumber: 427,
            ),
            winnerMap(slot: 1, prizeId: 'p2', publicName: 'Pedro A.'),
          ],
        ),
        entry: entryOf(),
      ),
      service: FakeRaffleService(),
    );

    expect(find.byKey(const Key('raffle-you-won')), findsOneWidget);
    expect(find.text('Resultado público'.toUpperCase()), findsOneWidget);
    expect(find.text('Mariana S. (você)'), findsOneWidget);
    expect(find.text('Pedro A.'), findsOneWidget);
    expect(find.text('Compartilhar que ganhei'), findsOneWidget);
  });

  testWidgets('sorteado sem ganhar: "não foi dessa vez" com o número', (
    tester,
  ) async {
    await pumpRaffleScreen(
      tester,
      page: const RaffleDetailPage(raffleId: testRaffleId),
      repository: FakeRaffleRepository(
        raffle: raffleOf(
          status: 'drawn',
          winners: [winnerMap(slot: 0, prizeId: 'p1')],
        ),
        entry: entryOf(),
      ),
      service: FakeRaffleService(),
    );

    expect(find.byKey(const Key('raffle-you-won')), findsNothing);
    expect(find.textContaining('Não foi dessa vez'), findsOneWidget);
    expect(find.textContaining('0427'), findsOneWidget);
  });

  testWidgets('cancelado: mostra o motivo', (tester) async {
    await pumpRaffleScreen(
      tester,
      page: const RaffleDetailPage(raffleId: testRaffleId),
      repository: FakeRaffleRepository(
        raffle: raffleOf(status: 'cancelled', cancelReason: 'Patrocínio caiu.'),
      ),
      service: FakeRaffleService(),
    );

    expect(find.textContaining('Motivo: Patrocínio caiu.'), findsOneWidget);
  });

  testWidgets('não encontrado', (tester) async {
    await pumpRaffleScreen(
      tester,
      page: const RaffleDetailPage(raffleId: testRaffleId),
      repository: FakeRaffleRepository(),
      service: FakeRaffleService(),
    );

    expect(find.text('Sorteio não encontrado'), findsOneWidget);
  });

  testWidgets('lista abre o detalhe', (tester) async {
    await pumpRaffleScreen(
      tester,
      page: const RaffleListPage(),
      repository: FakeRaffleRepository(raffles: [raffleOf()]),
      service: FakeRaffleService(),
    );

    expect(find.text('Kit Drop Shot de verão'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('raffle-tile-$testRaffleId')));
    await tester.pumpAndSettle();
    expect(find.text('ROTA:sorteio:$testRaffleId'), findsOneWidget);
  });
}
