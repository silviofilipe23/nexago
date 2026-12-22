import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/ladder/domain/ladder.dart';
import 'package:nexago_app/features/ladder/presentation/ladder_page.dart';
import 'package:nexago_app/features/ladder/presentation/widgets/ladder_hub_card.dart';

import '../support/ladder_fixtures.dart';
import '../support/ladder_harness.dart';

void main() {
  FakeLadderRepository repo({
    LadderStatus status = LadderStatus.running,
    bool member = true,
    Map<String, Object?> extra = const {},
  }) =>
      FakeLadderRepository(
        ladders: [
          testLadder(
            status: status,
            currentRound: status == LadderStatus.draft ? 0 : 3,
            extra: extra,
          ),
        ],
        entries: {
          'lad1': [
            for (final e in testEntries())
              if (member || e.id != testUid) e,
          ],
        },
        groups: status == LadderStatus.draft ? const [] : [testGroup()],
        rounds: const {3: roundStart},
      );

  group('LadderHubCard (Hub Competir)', () {
    testWidgets('fora de qualquer ranking, não ocupa espaço', (tester) async {
      await pumpLadderScreen(
        tester,
        page: const Scaffold(body: LadderHubCard()),
        repository: repo(member: false),
      );
      expect(find.byKey(LadderHubCard.cardKey), findsNothing);
    });

    testWidgets('num ranking só: mostra a posição e abre direto',
        (tester) async {
      await pumpLadderScreen(
        tester,
        page: const Scaffold(body: LadderHubCard()),
        repository: repo(),
      );
      expect(find.text('Ranking Padel 2027'), findsOneWidget);
      expect(find.text('Rodada 3 · você é o 12º'), findsOneWidget);

      await tester.tap(find.byKey(LadderHubCard.cardKey));
      await tester.pumpAndSettle();
      expect(find.text('ROTA:escada:lad1'), findsOneWidget);
    });
  });

  group('LadderPage', () {
    testWidgets('meu grupo com o passo da vez, prazos e a lista da divisão',
        (tester) async {
      await pumpLadderScreen(
        tester,
        page: const LadderPage(ladderId: 'lad1'),
        repository: repo(),
      );

      expect(find.text('MEU GRUPO · RODADA 3'), findsOneWidget);
      expect(find.text('Grupo 2'), findsOneWidget);
      expect(find.text('Você marca o jogo'), findsOneWidget);
      expect(find.text('Prazos'), findsOneWidget);
      expect(find.text('até sex, 05/02'), findsOneWidget);
      expect(find.text('Duda Reis (você)'), findsOneWidget);
      for (final uid in ['u1', 'u2', 'u3', 'u4', 'u5']) {
        expect(find.byKey(Key('ladder-rank-$uid')), findsOneWidget);
      }
      expect(
        find.descendant(
          of: find.byKey(const Key('ladder-rank-u1')),
          matching: find.text('Cat. A · Grupo 2'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('mostra uma etapa por rodada e os dados da liga',
        (tester) async {
      await pumpLadderScreen(
        tester,
        page: const LadderPage(ladderId: 'lad1'),
        repository: repo(extra: const {
          'finalRound': 5,
          'city': 'Goiânia',
          'description': 'Jogos no clube.',
          'organizationName': 'Clube Teste',
        }),
      );
      expect(find.text('Etapas'), findsOneWidget);
      expect(find.text('07/12 – 27/12'), findsOneWidget);
      expect(find.text('Concluída'), findsNWidgets(2));
      expect(find.text('Programada'), findsNWidgets(2));
      expect(find.text('Jogos no clube.'), findsOneWidget);
      expect(find.text('Organização: Clube Teste'), findsOneWidget);
    });

    testWidgets('liga aberta: quem não está nela entra pelo botão',
        (tester) async {
      final service = FakeLadderService();
      await pumpLadderScreen(
        tester,
        page: const LadderPage(ladderId: 'lad1'),
        repository: repo(member: false, extra: const {'acceptsNewcomers': true}),
        service: service,
      );
      await tester.tap(find.byKey(const Key('ladder-join')));
      await tester.pumpAndSettle();
      expect(service.calls.single.$1, 'join');
      expect(service.calls.single.$2, {'ladderId': 'lad1', 'divisionId': 'm'});
      expect(find.text('Você entrou na liga, no fim da lista.'), findsOneWidget);
    });

    testWidgets('sem entrada livre (ou já dentro), não oferece entrar',
        (tester) async {
      await pumpLadderScreen(
        tester,
        page: const LadderPage(ladderId: 'lad1'),
        repository: repo(member: false),
      );
      expect(find.byKey(const Key('ladder-join')), findsNothing);

      await pumpLadderScreen(
        tester,
        page: const LadderPage(ladderId: 'lad1'),
        repository: repo(extra: const {'acceptsNewcomers': true}),
      );
      expect(find.byKey(const Key('ladder-join')), findsNothing);
    });

    testWidgets('filtro de categoria', (tester) async {
      await pumpLadderScreen(
        tester,
        page: const LadderPage(ladderId: 'lad1'),
        repository: repo(),
      );
      final chip = find.widgetWithText(ChoiceChip, 'Cat. C');
      await tester.ensureVisible(chip);
      await tester.pumpAndSettle();
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('ladder-rank-u4')), findsOneWidget);
      expect(find.byKey(const Key('ladder-rank-u5')), findsOneWidget);
      expect(find.byKey(const Key('ladder-rank-u1')), findsNothing);
    });

    testWidgets('o card do grupo abre o grupo', (tester) async {
      await pumpLadderScreen(
        tester,
        page: const LadderPage(ladderId: 'lad1'),
        repository: repo(),
      );
      await tester.tap(find.byKey(const Key('ladder-my-group-card')));
      await tester.pumpAndSettle();
      expect(find.text('ROTA:grupo:lad1/3_m_2'), findsOneWidget);
    });

    testWidgets('antes da 1ª rodada: explica quando começa', (tester) async {
      await pumpLadderScreen(
        tester,
        page: const LadderPage(ladderId: 'lad1'),
        repository: repo(status: LadderStatus.draft),
      );
      expect(
        find.textContaining('A 1ª rodada começa em seg, 07/12'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('ladder-my-group-card')), findsNothing);
    });
  });
}
