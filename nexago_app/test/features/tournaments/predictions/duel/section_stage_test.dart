import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_view.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/tournament_predictions_logic.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_results_header.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_results_sheet.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_section.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_section_skeleton.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_stage.dart';

import '../ranking/ranking_test_support.dart';
import 'duel_domain_fixtures.dart';
import 'section_support.dart';

const _a = PredictionDuelSide.a;
const _b = PredictionDuelSide.b;
const _delay = PredictionsDuelSection.advanceDelay;

void main() {
  setUpAll(loadRankingFonts);

  group('avanço', () {
    testWidgets('um segundo depois do palpite novo, vai ao próximo que falta', (
      tester,
    ) async {
      final page = await pumpDuelPage(tester);
      await page.tap(_a);
      expect(page.current, 'j18');

      await page.wait(_delay);

      expect(page.current, 'j20');
      expect(find.textContaining('Você foi de'), findsOneWidget);
    });

    testWidgets('mudar de ideia antes do segundo recomeça a contagem', (
      tester,
    ) async {
      final page = await pumpDuelPage(tester);
      await page.tap(_a);
      await page.wait(const Duration(milliseconds: 500));
      await page.tap(_b);
      await page.wait(const Duration(milliseconds: 500));
      expect(page.current, 'j18');

      await page.wait(_delay);

      expect(page.current, 'j20');
      expect(page.pickOn('j18'), _b);
    });

    testWidgets('trocar um palpite antigo não anda', (tester) async {
      final page = await pumpDuelPage(tester);
      await page.tapText('Pular');
      await page.rest();
      await page.tap(_a);
      await page.rest();
      // Fechada a final, falta só o j18; volta-se à final para trocar.
      expect(page.current, 'j18');
      await page.tapText('Pular');
      await page.rest();
      expect(page.current, 'j20');

      await page.tap(_b);
      await page.rest();

      expect(page.current, 'j20');
      expect(page.pickOn('j20'), _b);
    });

    testWidgets('navegar antes do segundo cancela', (tester) async {
      final page = await pumpDuelPage(tester);
      await page.tap(_a);
      await tester.tap(find.bySemanticsLabel(RegExp('^Próximo')).last);
      await page.settle();
      expect(page.current, 'j20');
      await tester.tap(find.bySemanticsLabel('Jogo anterior'));
      await page.settle();
      expect(page.current, 'j18');

      await page.rest();

      expect(page.current, 'j18');
    });

    testWidgets('abrir as regras cancela: o palco não anda por baixo', (
      tester,
    ) async {
      final page = await pumpDuelPage(tester);
      await page.tap(_a);
      await tester.tap(find.bySemanticsLabel('Como pontuar'));
      await page.rest();

      expect(page.current, 'j18');
    });

    testWidgets('fora da vista o palco não anda', (tester) async {
      final page = await pumpDuelPage(tester);
      await page.tap(_a);
      await tester.tap(find.bySemanticsLabel('Ranking'));
      await page.rest();
      await tester.tap(find.bySemanticsLabel('Meus palpites'));
      await page.rest();

      expect(page.current, 'j18');
      expect(page.pickOn('j18'), _a);
    });

    testWidgets('fechar a tela no meio da contagem não quebra', (tester) async {
      final page = await pumpDuelPage(tester);
      await page.tap(_a);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(_delay * 2);

      expect(tester.takeException(), isNull);
      expect(page.repository.submissions, hasLength(1));
    });

    testWidgets('com o último palpite dado, fica e oferece torcer', (
      tester,
    ) async {
      final page = await pumpDuelPage(tester);
      await page.tap(_a);
      await page.rest();
      await page.tap(_a);
      await page.rest();
      expect(page.current, 'j20');
      expect(find.text('Tudo palpitado'), findsOneWidget);

      await page.tapText(page.view.footer.finishLabel!);

      expect(page.current, 'j15');
      expect(page.view.current?.isLive, isTrue);
    });
  });

  testWidgets('palpitar não reordena a fila', (tester) async {
    final page = await pumpDuelPage(tester);
    final before = idsOf(page.view);

    await page.tap(_a);
    await page.rest();

    expect(idsOf(page.view), before);
  });

  testWidgets('o jogo que começa com o atleta nele cede o lugar ao vizinho', (
    tester,
  ) async {
    final page = await pumpDuelPage(tester);
    await page.tap(_a);

    await page.receive(
      replacing(duelCards, duelCard('j18', status: kDuelLive, sets: '1-0')),
    );

    expect(idsOf(page.view), isNot(contains('j18')));
    expect(page.current, 'j20');
    // O avanço que estava por vir era do jogo que saiu.
    await page.rest();
    expect(page.current, 'j20');
    expect(tester.takeException(), isNull);
  });

  testWidgets('tocar num jogo ao vivo avisa que travou', (tester) async {
    final page = await pumpDuelPage(
      tester,
      cards: [
        for (final card in duelCards)
          if (!canPredictMatch(card.match)) card,
      ],
    );
    expect(page.current, 'j15');

    await page.tap(_a);

    expect(
      find.text('O palpite travou quando o jogo começou.'),
      findsOneWidget,
    );
    expect(page.repository.submissions, isEmpty);
  });

  group('folhas', () {
    testWidgets('"Trocar" fecha a folha e leva ao jogo', (tester) async {
      final page = await pumpDuelPage(tester);
      await page.tapText('Resultados');
      await page.rest();
      expect(_isRaised(tester), isTrue);

      final change = find.text('Trocar').hitTestable();
      await tester.ensureVisible(find.text('Trocar').last);
      await page.rest();
      await tester.tap(change.last);
      await page.rest();

      expect(_isRaised(tester), isFalse);
      expect(page.current, 'j19');
    });

    testWidgets('um jogo da lista leva até ele', (tester) async {
      final page = await pumpDuelPage(tester);
      await page.tapText('Ver os 4');
      await page.rest();

      await page.tapText('Caio e Juca');
      await page.rest();

      expect(page.current, 'j19');
      expect(find.text('Toque num jogo para ir até ele'), findsNothing);
    });

    testWidgets('a lista aberta acompanha o filtro e as partidas', (
      tester,
    ) async {
      final page = await pumpDuelPage(tester);
      await page.tapText('Ver os 4');
      await page.rest();
      final sheet = find.byType(BottomSheet);
      Finder inSheet(String text) =>
          find.descendant(of: sheet, matching: find.text(text));
      expect(inSheet('Caio e Juca'), findsOneWidget);

      await tester.tap(inSheet('Feminino Iniciante').first);
      await page.rest();
      expect(inSheet('Caio e Juca'), findsNothing);
      expect(inSheet('Sol e Vivi'), findsOneWidget);

      await page.receive(
        replacing(duelCards, duelCard('j17', status: kDuelLive)),
      );
      expect(inSheet('Sol e Vivi'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('carga', () {
    testWidgets('esperando as partidas, mostra o esqueleto', (tester) async {
      await pumpDuelPage(tester, cardsStream: const Stream.empty());

      expect(find.byType(DuelSectionSkeleton), findsOneWidget);
      expect(find.bySemanticsLabel('Carregando'), findsOneWidget);
    });

    testWidgets('partidas que falham dizem o que houve', (tester) async {
      await pumpDuelPage(tester, cardsStream: Stream.error(Exception('x')));

      expect(
        find.text('Não foi possível carregar as partidas do torneio.'),
        findsOneWidget,
      );
      expect(find.text('Tentar de novo'), findsOneWidget);
    });

    testWidgets('ranking que falha não derruba o palco', (tester) async {
      final page = await pumpDuelPage(
        tester,
        repository: FakeDuelRepository(saved: biaPicks)..entries = null,
      );

      expect(page.current, 'j18');
      expect(find.text('Ver ranking'), findsOneWidget);
      await page.tap(_a);
      await page.rest();
      expect(page.current, 'j20');
      expect(tester.takeException(), isNull);
    });

    testWidgets('sem jogo aberto a folha de resultados já abre em cima', (
      tester,
    ) async {
      final page = await pumpDuelPage(tester, cards: duelCards.sublist(0, 14));

      expect(page.view.games, isEmpty);
      expect(_isRaised(tester), isTrue);
    });

    testWidgets('sem jogo nem resultado, o recado fica à vista', (
      tester,
    ) async {
      final page = await pumpDuelPage(
        tester,
        repository: FakeDuelRepository(),
        cards: const [],
      );

      expect(_isRaised(tester), isFalse);
      expect(
        find.text(page.view.emptyStage!.title).hitTestable(),
        findsOneWidget,
      );
    });
  });

  testWidgets('o palco termina onde a folha fechada começa', (tester) async {
    await pumpDuelPage(tester);

    final stage = tester.widget<DuelStage>(find.byType(DuelStage));
    final context = tester.element(find.byType(DuelResultsSheet));
    expect(
      stage.bottomInset,
      DuelResultsSheet.peekHeight(context) + kRankingPhoneInsets.bottom,
    );
  });
}

bool _isRaised(WidgetTester tester) =>
    tester.widget<DuelResultsHeader>(find.byType(DuelResultsHeader)).raised;
