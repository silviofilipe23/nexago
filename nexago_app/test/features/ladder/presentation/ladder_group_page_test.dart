import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/ladder/domain/ladder_group.dart';
import 'package:nexago_app/features/ladder/domain/ladder_repository.dart';
import 'package:nexago_app/features/ladder/presentation/ladder_group_page.dart';

import '../support/ladder_fixtures.dart';
import '../support/ladder_harness.dart';

void main() {
  const page = LadderGroupPage(ladderId: 'lad1', groupId: '3_m_2');

  FakeLadderRepository repo(LadderGroup group) => FakeLadderRepository(
        ladders: [testLadder()],
        entries: {'lad1': testEntries()},
        groups: [group],
        rounds: const {3: roundStart},
      );

  Future<void> tapKey(WidgetTester tester, String key) async {
    final finder = find.byKey(Key(key));
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('quem marca: propõe dia e hora (horário de Brasília)',
      (tester) async {
    final service = FakeLadderService();
    await pumpLadderScreen(tester,
        page: page, repository: repo(testGroup()), service: service);

    expect(find.text('Você marca o jogo'), findsOneWidget);
    expect(find.text('marca o jogo'), findsNothing,
        reason: 'a tag vem junto da categoria');
    expect(find.textContaining('Cat. C · marca o jogo'), findsOneWidget);

    await tapKey(tester, 'ladder-action-propose');
    await tapKey(tester, 'ladder-propose-submit');
    expect(find.text('Escolha o dia e a hora do jogo.'), findsOneWidget);
    expect(service.calls, isEmpty);

    await tapKey(tester, 'ladder-propose-when');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const Key('ladder-propose-place')), 'Arena Leste');
    await tapKey(tester, 'ladder-propose-submit');

    expect(service.calls.single.$1, 'proposeDate');
    expect(service.calls.single.$2['startsAt'], sp(2, 2, 19));
    expect(service.calls.single.$2['place'], 'Arena Leste');
    expect(find.text('Proposta enviada. O grupo foi avisado.'), findsOneWidget);
  });

  testWidgets('responde à proposta de outro', (tester) async {
    final service = FakeLadderService();
    await pumpLadderScreen(
      tester,
      page: page,
      repository: repo(testGroup(proposals: [
        proposal('p1', 'u1', sp(2, 6, 19), answers: {'u2': 'yes'}),
      ])),
      service: service,
    );
    expect(find.text('Responda à proposta'), findsOneWidget);
    expect(find.text('sáb, 06/02 às 19:00'), findsOneWidget);
    expect(find.textContaining('2/4 sim'), findsOneWidget);

    await tapKey(tester, 'ladder-answer-no-p1');
    expect(service.calls.single.$1, 'answerProposal');
    expect(service.calls.single.$2['answer'], LadderAnswer.no);
  });

  testWidgets('erro da callable vira frase amigável no snackbar',
      (tester) async {
    final service = FakeLadderService()..error = Exception('boom');
    await pumpLadderScreen(
      tester,
      page: page,
      repository: repo(testGroup(proposals: [
        proposal('p1', 'u1', sp(2, 6, 19)),
      ])),
      service: service,
    );
    await tapKey(tester, 'ladder-answer-yes-p1');
    expect(find.textContaining('Não foi possível responder'), findsOneWidget);
  });

  testWidgets('dia 6 sem consenso: o 1º do grupo fixa uma das datas',
      (tester) async {
    final service = FakeLadderService();
    await pumpLadderScreen(
      tester,
      page: page,
      repository: repo(testGroup(proposals: [
        proposal('p1', 'u4', sp(2, 9, 19), answers: {'u2': 'no'}),
      ])),
      service: service,
      uid: 'u1',
      now: sp(2, 6, 10),
    );
    expect(find.text('Você fixa a data'), findsOneWidget);
    await tapKey(tester, 'ladder-fix-p1');
    expect(service.calls.single.$1, 'fixDate');
    expect(service.calls.single.$2['proposalId'], 'p1');
  });

  testWidgets('depois do jogo: lança o placar dos 3 jogos', (tester) async {
    final service = FakeLadderService();
    await pumpLadderScreen(
      tester,
      page: page,
      repository: repo(testGroup(
        proposals: [proposal('p1', 'u4', sp(2, 6, 19))],
        fixed: {'proposalId': 'p1', 'by': 'consensus'},
      )),
      service: service,
      now: sp(2, 6, 21),
    );
    expect(find.text('Jogo marcado'), findsOneWidget);

    await tapKey(tester, 'ladder-action-report');
    await tester.enterText(find.byKey(const Key('ladder-score-0-a')), '6');
    await tester.enterText(find.byKey(const Key('ladder-score-0-b')), '3');
    await tester.enterText(find.byKey(const Key('ladder-score-1-a')), '6');
    await tester.enterText(find.byKey(const Key('ladder-score-1-b')), '5');
    await tester.enterText(find.byKey(const Key('ladder-score-2-a')), '7');
    await tester.enterText(find.byKey(const Key('ladder-score-2-b')), '6');
    await tester.pumpAndSettle();
    await tapKey(tester, 'ladder-score-submit');
    expect(find.byKey(const Key('ladder-score-error')), findsOneWidget);
    expect(service.calls, isEmpty);

    await tester.enterText(find.byKey(const Key('ladder-score-1-b')), '1');
    await tester.enterText(find.byKey(const Key('ladder-score-2-tb-a')), '7');
    await tester.enterText(find.byKey(const Key('ladder-score-2-tb-b')), '4');
    await tester.pumpAndSettle();
    await tapKey(tester, 'ladder-score-submit');

    expect(service.calls.single.$1, 'reportResult');
    final games = service.calls.single.$2['games']! as List;
    expect(games, hasLength(3));
    expect(games[2], {
      'sets': [
        {
          'a': 7,
          'b': 6,
          'tb': {'a': 7, 'b': 4},
        },
      ],
      'interrupted': false,
    });
  });

  testWidgets('placar lançado por outro: contesta em 24h', (tester) async {
    final service = FakeLadderService();
    await pumpLadderScreen(
      tester,
      page: page,
      repository: repo(testGroup(
        resultStatus: 'reported',
        reportedBy: 'u2',
        reportedAt: sp(2, 6, 22),
        sets: playedSets,
      )),
      service: service,
      now: sp(2, 7, 9),
    );
    expect(find.text('7×6 (7-4)'), findsOneWidget);
    expect(find.byKey(const Key('ladder-standing-u1')), findsOneWidget);

    await tapKey(tester, 'ladder-action-contest');
    await tester.enterText(
        find.byKey(const Key('ladder-contest-reason')), 'O jogo 2 foi 6×4');
    await tapKey(tester, 'ladder-contest-submit');
    expect(service.calls.single.$1, 'contestResult');
    expect(service.calls.single.$2['reason'], 'O jogo 2 foi 6×4');
  });

  testWidgets('empate: registra o desempate entre os empatados',
      (tester) async {
    final service = FakeLadderService();
    await pumpLadderScreen(
      tester,
      page: page,
      repository: repo(testGroup(
        resultStatus: 'confirmed',
        sets: [
          [set(6, 4)],
          [set(6, 4)],
          [set(4, 6)],
        ],
      )),
      service: service,
      now: sp(2, 9),
    );
    expect(find.textContaining('Empate entre Ana, Bia, Duda'), findsOneWidget);
    await tapKey(tester, 'ladder-action-tiebreak');
    await tester.tap(find.descendant(
      of: find.byKey(const Key('ladder-tiebreak-u4')),
      matching: find.byTooltip('Subir'),
    ));
    await tester.pumpAndSettle();
    await tapKey(tester, 'ladder-tiebreak-submit');
    expect(service.calls.single.$1, 'reportTiebreak');
    expect(service.calls.single.$2['order'], ['u1', 'u4', 'u2']);
  });

  testWidgets('chama o colega no WhatsApp', (tester) async {
    final service = FakeLadderService()
      ..contacts = const [
        LadderContact(uid: 'u1', whatsapp: '5562999990001'),
      ];
    final links = <String>[];
    await pumpLadderScreen(
      tester,
      page: page,
      repository: repo(testGroup()),
      service: service,
      openedLinks: links,
    );
    await tapKey(tester, 'ladder-action-contacts');
    expect(find.text('Sem WhatsApp no cadastro'), findsNWidgets(2));
    await tester.tap(find.descendant(
      of: find.byKey(const Key('ladder-contact-u1')),
      matching: find.byTooltip('Abrir WhatsApp'),
    ));
    await tester.pumpAndSettle();
    expect(links, ['https://wa.me/5562999990001']);
  });

  testWidgets('quem não é do grupo só vê', (tester) async {
    await pumpLadderScreen(
      tester,
      page: page,
      repository: repo(testGroup(proposals: [
        proposal('p1', 'u4', sp(2, 6, 19)),
      ])),
      uid: 'u9',
    );
    expect(find.byKey(const Key('ladder-step-card')), findsNothing);
    expect(find.byKey(const Key('ladder-answer-yes-p1')), findsNothing);
    expect(find.text('Atletas'), findsOneWidget);
  });
}
