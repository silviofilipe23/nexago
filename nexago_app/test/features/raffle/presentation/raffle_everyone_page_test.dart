import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/raffle/domain/raffle_labels.dart';
import 'package:nexago_app/features/raffle/presentation/raffle_detail_page.dart';
import 'package:nexago_app/features/raffle/presentation/raffle_list_page.dart';
import 'package:nexago_app/features/raffle/presentation/widgets/raffle_hub_card.dart';

import '../support/raffle_fixtures.dart';
import '../support/raffle_harness.dart';

final _requirements = [
  requirementMap('a1', 'profile_complete'),
  requirementMap('a2', 'sport', sports: ['beachTennis']),
];

void main() {
  testWidgets('todo mundo, concorrendo: sem Participar e sem número', (
    tester,
  ) async {
    await pumpRaffleScreen(
      tester,
      page: const RaffleDetailPage(raffleId: testRaffleId),
      repository: FakeRaffleRepository(
        raffle: raffleOf(entryMode: 'everyone', requirements: _requirements),
      ),
      service: FakeRaffleService(
        eligibilityResult: everyoneEligibility(
          requirements: {'a1': true, 'a2': true},
        ),
      ),
    );

    expect(find.text(raffleEveryoneExplanation), findsOneWidget);
    expect(find.byKey(const Key('raffle-everyone-in')), findsOneWidget);
    expect(find.text('Você está concorrendo'), findsOneWidget);
    expect(find.text('Vale para todos'), findsOneWidget);
    expect(find.text('Ter cadastro completo no nexaGO'), findsOneWidget);
    expect(find.text(raffleAppInstalledLabel), findsOneWidget);
    expect(find.text(raffleAppInstalledHint), findsNothing);
    expect(find.byKey(const Key('raffle-join')), findsNothing);
    expect(find.byKey(const Key('raffle-join-pending')), findsNothing);
    expect(find.byKey(const Key('raffle-lucky-number')), findsNothing);
    expect(find.byKey(const Key('raffle-instagram-field')), findsNothing);
  });

  testWidgets(
    'todo mundo sem o app registrado: dica e atalho de notificações',
    (tester) async {
      await pumpRaffleScreen(
        tester,
        page: const RaffleDetailPage(raffleId: testRaffleId),
        repository: FakeRaffleRepository(
          raffle: raffleOf(entryMode: 'everyone', requirements: _requirements),
        ),
        service: FakeRaffleService(
          eligibilityResult: everyoneEligibility(
            requirements: {'a1': true, 'a2': false},
            appInstalled: false,
          ),
        ),
      );

      expect(find.byKey(const Key('raffle-everyone-missing')), findsOneWidget);
      expect(find.text('Você ainda não está concorrendo'), findsOneWidget);
      expect(find.text('Faltam 2 requisitos para concorrer.'), findsOneWidget);
      expect(find.text(raffleAppInstalledHint), findsOneWidget);
      expect(find.text('Editar perfil'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey('raffle-action-app_installed')),
      );
      await tester.pumpAndSettle();
      expect(find.text('ROTA:notificacoes'), findsOneWidget);
    },
  );

  testWidgets('todo mundo, cadastro não concluído: pede para completar', (
    tester,
  ) async {
    await pumpRaffleScreen(
      tester,
      page: const RaffleDetailPage(raffleId: testRaffleId),
      repository: FakeRaffleRepository(raffle: raffleOf(entryMode: 'everyone')),
      service: FakeRaffleService(
        eligibilityResult: everyoneEligibility(participating: false),
      ),
    );

    expect(
      find.text('Conclua seu cadastro no nexaGO para concorrer.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('raffle-everyone-complete-profile')));
    await tester.pumpAndSettle();
    expect(find.text('ROTA:perfil'), findsOneWidget);
  });

  testWidgets('todo mundo sorteado: total, ganhou pelo uid, sem números', (
    tester,
  ) async {
    await pumpRaffleScreen(
      tester,
      page: const RaffleDetailPage(raffleId: testRaffleId),
      repository: FakeRaffleRepository(
        raffle: raffleOf(
          entryMode: 'everyone',
          status: 'drawn',
          drawEntrantCount: 312,
          winners: [
            winnerMap(
              slot: 0,
              prizeId: 'p1',
              uid: testUid,
              publicName: 'Mariana S.',
              luckyNumber: null,
            ),
            winnerMap(
              slot: 1,
              prizeId: 'p2',
              publicName: 'Pedro A.',
              luckyNumber: null,
            ),
          ],
        ),
      ),
      service: FakeRaffleService(),
    );

    expect(find.text('Concorreram 312 atletas'), findsOneWidget);
    expect(find.byKey(const Key('raffle-you-won')), findsOneWidget);
    expect(find.text('Mariana S. (você)'), findsOneWidget);
    expect(find.text('Pedro A.'), findsOneWidget);
    expect(find.textContaining(RegExp(r'^\d{4}$')), findsNothing);
    expect(find.textContaining('Não foi dessa vez'), findsNothing);
  });

  testWidgets('lista marca a modalidade de cada sorteio', (tester) async {
    await pumpRaffleScreen(
      tester,
      page: const RaffleListPage(),
      repository: FakeRaffleRepository(
        raffles: [raffleOf(entryMode: 'everyone')],
      ),
      service: FakeRaffleService(),
    );
    expect(find.text('TODO MUNDO'), findsOneWidget);
  });

  testWidgets('lista: sorteio com inscrição', (tester) async {
    await pumpRaffleScreen(
      tester,
      page: const RaffleListPage(),
      repository: FakeRaffleRepository(raffles: [raffleOf()]),
      service: FakeRaffleService(),
    );
    expect(find.text('INSCRIÇÃO'), findsOneWidget);
  });

  testWidgets('Hub: sorteio todo mundo avisa que não tem inscrição', (
    tester,
  ) async {
    await pumpRaffleScreen(
      tester,
      page: const Scaffold(body: RaffleHubCard()),
      repository: FakeRaffleRepository(
        raffles: [raffleOf(entryMode: 'everyone')],
      ),
      service: FakeRaffleService(),
    );
    expect(
      find.text('Kit Drop Shot de verão · todo mundo concorre, sem inscrição'),
      findsOneWidget,
    );
  });
}
