import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_dock.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_sheet_head.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_sheet_section.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_top_bar.dart';

import 'body_test_support.dart';
import 'sheet_test_support.dart';
import 'sheet_view_fixtures.dart';

void main() {
  setUpAll(loadScoreboardFonts);

  const mid = BodyHarness.mid;
  const high = BodyHarness.high;
  const headAtHigh = 184.0;
  const headBottom = headAtHigh + 60;

  Finder title(String text) => find.descendant(
    of: find.byType(ScoreboardSectionTitle),
    matching: find.text(text),
  );

  Future<BodyHarness> open(
    WidgetTester tester, {
    CategoryScoreboardView? view,
    double width = 390,
    double height = 844,
    double top = safeTop,
    double bottom = safeBottom,
    double textScale = 1,
    Brightness brightness = Brightness.dark,
    bool reduceMotion = false,
    TargetPlatform platform = TargetPlatform.iOS,
  }) async {
    useScreen(
      tester,
      width: width,
      height: height,
      top: top,
      bottom: bottom,
      textScale: textScale,
    );
    final body = BodyHarness(tester);
    await body.open(
      view ?? saturday,
      brightness: brightness,
      reduceMotion: reduceMotion,
      platform: platform,
    );
    return body;
  }

  group('encaixes', () {
    testWidgets('abre no meio, com a folha onde as medidas mandam', (
      tester,
    ) async {
      final body = await open(tester);

      expect(body.offset, mid);
      expect(body.headTop, 460);
      expect(tester.getSize(find.byType(ScoreboardStage)).height, 460 + 24);
    });

    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      testWidgets('solta no caminho, assenta no sentido do gesto, $platform', (
        tester,
      ) async {
        final body = await open(tester, platform: platform);

        await body.dragSlowly(const Offset(195, 640), -80);
        expect(body.offset, moreOrLessEquals(high, epsilon: 0.5));

        await body.dragSlowly(const Offset(195, 210), 80);
        expect(body.offset, moreOrLessEquals(mid, epsilon: 0.5));

        await body.dragSlowly(const Offset(195, 640), 50);
        expect(body.offset, moreOrLessEquals(0, epsilon: 0.5));
      });

      testWidgets('um peteleco curto já troca de encaixe, $platform', (
        tester,
      ) async {
        final body = await open(tester, platform: platform);

        await body.flickHeadUp();
        await settleFor(tester);

        expect(body.offset, moreOrLessEquals(high, epsilon: 0.5));
      });

      testWidgets('o embalo da lista para no começo dela, $platform', (
        tester,
      ) async {
        final body = await open(tester, platform: platform);
        await body.goHigh();
        body.position.jumpTo(high + 200);
        await settleFor(tester);

        await tester.flingFrom(
          const Offset(195, 500),
          const Offset(0, 80),
          4000,
        );
        await settleFor(tester, 2500);

        expect(body.offset, moreOrLessEquals(high, epsilon: 0.5));
      });
    }

    testWidgets('mexer pouco volta ao encaixe em que estava', (tester) async {
      final body = await open(tester);

      await body.dragSlowly(const Offset(195, 640), -20);

      expect(body.offset, moreOrLessEquals(mid, epsilon: 0.5));
    });

    testWidgets('arrastar em cima do palco move a folha', (tester) async {
      final body = await open(tester);

      await body.dragSlowly(const Offset(195, 300), -90);

      expect(body.offset, moreOrLessEquals(high, epsilon: 0.5));
    });

    testWidgets('com movimento reduzido assenta sem animar', (tester) async {
      final body = await open(tester, reduceMotion: true);

      final gesture = await tester.startGesture(const Offset(195, 640));
      await gesture.moveBy(const Offset(0, -20));
      await gesture.moveBy(const Offset(0, -80));
      await tester.pump(const Duration(milliseconds: 200));
      await gesture.up();
      await tester.pump();
      await tester.pump();

      expect(body.offset, high);
    });

    testWidgets('segurar o dedo no meio do caminho não assenta sozinho', (
      tester,
    ) async {
      final body = await open(tester);
      final gesture = await tester.startGesture(const Offset(195, 640));
      await gesture.moveBy(const Offset(0, -20));
      await gesture.moveBy(const Offset(0, -100));
      await settleFor(tester);

      expect(body.offset, inExclusiveRange(mid + 60, high - 60));
      await gesture.up();
      await settleFor(tester);
      expect(body.offset, moreOrLessEquals(high, epsilon: 0.5));
    });

    testWidgets('tela baixa: sem placar grande, o zoom não tira do meio', (
      tester,
    ) async {
      final body = await open(tester, width: 375, height: 667);
      expect(body.stage.metrics.hasBigScore, isFalse);
      expect(body.offset, 0);

      body.stage.onToggleZoom();
      await settleFor(tester);

      expect(body.offset, 0);
      expect(body.headTop, 460);
    });
  });

  group('lista', () {
    testWidgets('a cabeça fica presa e os títulos grudam sob ela', (
      tester,
    ) async {
      final body = await open(tester);

      body.position.jumpTo(high + 400);
      await settleFor(tester);

      expect(body.headTop, headAtHigh);
      expect(tester.getSize(find.byType(ScoreboardStage)).height, headAtHigh);
      final sticky = find.ancestor(
        of: title('Encerrados'),
        matching: find.byType(ScoreboardSectionTitle),
      );
      expect(tester.getTopLeft(sticky).dy, headBottom);
    });

    testWidgets('o grupo seguinte empurra o título anterior', (tester) async {
      final body = await open(tester);
      await body.goHigh();
      // Rola até o título seguinte ficar a meio título da cabeça.
      body.position.jumpTo(body.position.maxScrollExtent);
      await settleFor(tester);
      Finder block(String text) => find.ancestor(
        of: title(text),
        matching: find.byType(ScoreboardSectionTitle),
      );
      const half = 18.0;
      // No tamanho do desenho o fim da lista não chega lá: uma tela mais baixa
      // chega.
      tester.view.physicalSize = const Size(390, 600);
      await settleFor(tester);
      final gap =
          tester.getTopLeft(block('A definir')).dy - (headBottom + half);
      body.position.jumpTo(body.offset + gap);
      await tester.pump();

      expect(tester.getTopLeft(block('A definir')).dy, headBottom + half);
      expect(tester.getTopLeft(block('Encerrados')).dy, headBottom - half);
    });

    testWidgets('no fim da rolagem a última linha está livre da doca', (
      tester,
    ) async {
      final body = await open(tester);
      for (var i = 0; i < 3; i++) {
        body.position.jumpTo(body.position.maxScrollExtent);
        await settleFor(tester);
      }

      final last = tester.getRect(find.text('Vencedor do jogo 14'));
      // O esmaecimento começa 24 acima da doca.
      expect(last.bottom, lessThanOrEqualTo(body.dockTop - 24));
    });

    testWidgets('linha escondida atrás do pé da tela não recebe toque', (
      tester,
    ) async {
      final body = await open(tester);
      await body.goHigh();

      await tester.tapAt(const Offset(195, 828));
      await tester.tapAt(const Offset(195, 751));
      await settleFor(tester);

      expect(body.calls, isEmpty);
    });

    testWidgets('com um jogo só a folha ainda sobe até o alto', (tester) async {
      final body = await open(
        tester,
        view: changed(
          saturday,
          sections: [saturday.sections.first],
          withoutMyNext: true,
        ),
      );

      await body.goHigh();

      expect(body.offset, high);
      expect(body.headTop, headAtHigh);
      expect(body.position.maxScrollExtent, high);
    });
  });

  group('toques', () {
    testWidgets('a cabeça alterna alto e meio, e volta para onde se lia', (
      tester,
    ) async {
      final body = await open(tester);
      await body.goHigh();
      expect(body.offset, high);
      body.position.jumpTo(high + 150);
      await settleFor(tester);

      await body.tap(find.byType(ScoreboardSheetHead));
      expect(body.offset, mid);

      await body.tap(find.byType(ScoreboardSheetHead));
      expect(body.offset, high + 150);
    });

    testWidgets('linha encerrada abre a partida', (tester) async {
      final body = await open(tester);
      await body.goHigh();

      await body.tap(find.text('#8'));

      expect(body.calls, ['partida j8']);
      expect(body.offset, high);
    });

    testWidgets('linha agendada fixa a partida, desce ao meio e desliza '
        'quando a página chega', (tester) async {
      final body = await open(tester);
      await body.goHigh();

      await body.tap(find.text('#12'));
      expect(body.calls, ['fixar j12']);
      expect(body.offset, mid);
      expect(body.shownMatchId, 'j9');

      await body.update(
        changed(saturday, pages: [...livePages, clockPage(12, isPinned: true)]),
      );
      await settleFor(tester);

      expect(body.shownMatchId, 'j12');
    });

    testWidgets('bloco laranja fixa a partida sem tirar a folha do meio', (
      tester,
    ) async {
      final body = await open(tester);

      await body.tap(find.text('Quadra 2, jogo 11'));

      expect(body.calls, ['fixar j11']);
      expect(body.offset, mid);
    });

    testWidgets('cartão do dia fixa a partida', (tester) async {
      final body = await open(tester, view: kickoff);

      await body.tap(find.text('Quadra 1, jogo 5'));

      expect(body.calls, ['fixar j5']);
    });

    testWidgets('partida que já é página só desliza até ela', (tester) async {
      final body = await open(tester);
      await body.goHigh();

      body.stage.onStripTap('j10');
      await settleFor(tester);

      expect(body.calls, isEmpty);
      expect(body.shownMatchId, 'j10');
      expect(body.offset, mid);
    });

    testWidgets('deslizar o palco para o lado passa a página sem mexer na '
        'folha', (tester) async {
      final body = await open(tester);

      await tester.dragFrom(const Offset(300, 250), const Offset(-240, 12));
      await settleFor(tester);

      expect(body.shownMatchId, 'j10');
      expect(body.offset, mid);
    });

    testWidgets('a próxima passa em ciclo', (tester) async {
      final body = await open(tester);

      body.stage.onNextPage();
      await settleFor(tester);
      expect(body.shownMatchId, 'j10');

      body.stage.onNextPage();
      await settleFor(tester);
      expect(body.shownMatchId, 'j9');
      expect(body.calls, isEmpty);
    });

    testWidgets('fixar outra logo depois do X não perde a nova', (
      tester,
    ) async {
      final body = await open(
        tester,
        view: changed(
          saturday,
          pages: [...livePages, clockPage(12, isPinned: true)],
        ),
      );
      body.stage.onStripTap('j12');
      await settleFor(tester);

      body.stage.onNextPage();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('Quadra 2, jogo 11'));
      await body.update(
        changed(saturday, pages: [...livePages, clockPage(11, isPinned: true)]),
      );
      await settleFor(tester);

      expect(body.calls, ['fixar j11']);
      expect(body.shownMatchId, 'j11');
    });

    testWidgets('fixar outra e o deslize acabar antes de ela chegar', (
      tester,
    ) async {
      final pinned = changed(
        saturday,
        pages: [...livePages, clockPage(12, isPinned: true)],
      );
      final body = await open(tester, view: pinned);
      body.stage.onStripTap('j12');
      await settleFor(tester);

      body.stage.onNextPage();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('Quadra 2, jogo 11'));
      await settleFor(tester);

      expect(body.calls, ['fixar j11']);
    });

    testWidgets('pedir de volta a que estava saindo a mantém', (tester) async {
      final body = await open(
        tester,
        view: changed(
          saturday,
          pages: [...livePages, clockPage(12, isPinned: true)],
        ),
      );
      body.stage.onStripTap('j12');
      await settleFor(tester);

      body.stage.onNextPage();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      body.stage.onStripTap('j12');
      await settleFor(tester);

      expect(body.calls, isEmpty);
      expect(body.shownMatchId, 'j12');
    });

    testWidgets('na fixada, volta à primeira e só então a tira', (
      tester,
    ) async {
      final body = await open(
        tester,
        view: changed(
          saturday,
          pages: [...livePages, clockPage(12, isPinned: true)],
        ),
      );
      body.stage.onStripTap('j12');
      await settleFor(tester);
      expect(body.shownMatchId, 'j12');

      body.stage.onNextPage();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(body.calls, isEmpty);
      await settleFor(tester);

      expect(body.calls, ['desafixar']);
      expect(body.shownMatchId, 'j9');
    });

    testWidgets('o zoom alterna entre o meio e o placar grande', (
      tester,
    ) async {
      final body = await open(tester);

      body.stage.onToggleZoom();
      await settleFor(tester);
      expect(body.offset, 0);

      body.stage.onToggleZoom();
      await settleFor(tester);
      expect(body.offset, mid);
    });

    testWidgets('a visão já escolhida avisa e traz a folha ao meio', (
      tester,
    ) async {
      final body = await open(tester);
      await body.goHigh();

      await body.tap(find.text('Partidas'));

      expect(body.calls, ['visão Partidas']);
      expect(body.offset, mid);
    });

    testWidgets('outra visão só avisa', (tester) async {
      final body = await open(tester);

      await body.tap(find.text('Chave'));

      expect(body.calls, ['visão Chave']);
      expect(body.offset, mid);
    });

    testWidgets('escolher filtro avisa e sobe a folha ao começo da lista', (
      tester,
    ) async {
      final body = await open(tester);
      await body.tap(find.text('Filtrar'));

      await body.tap(find.text('Meus jogos'));

      expect(body.calls, ['filtro ${ScoreboardFilterIds.mine}']);
      expect(body.offset, high);
    });

    testWidgets('pôr no palco fecha as opções de filtro', (tester) async {
      final body = await open(tester);
      await body.tap(find.text('Filtrar'));
      expect(find.text('Partidas'), findsNothing);

      await body.tap(find.text('Quadra 2, jogo 11'));

      expect(find.text('Partidas'), findsOneWidget);
    });

    testWidgets('sinos e voltar chegam a quem usa', (tester) async {
      final body = await open(tester);

      await body.tap(find.bySemanticsLabel(RegExp('^Seguir o jogo 12')));
      await body.tap(find.bySemanticsLabel('Voltar'));

      expect(body.calls, ['seguir j12', 'voltar']);
    });

    for (final (name, finder, expected) in [
      ('voltar', () => find.bySemanticsLabel('Voltar'), ['voltar']),
      ('a doca', () => find.text('Grupos'), ['visão Grupos']),
      ('a cabeça da folha', () => find.byType(ScoreboardSheetHead), <String>[]),
    ]) {
      testWidgets('$name responde ao primeiro toque durante a inércia', (
        tester,
      ) async {
        final body = await open(tester, view: decision);
        await body.goHigh();
        await tester.flingFrom(
          const Offset(195, 600),
          const Offset(0, -100),
          1500,
        );
        await tester.pump(const Duration(milliseconds: 60));
        expect(body.position.isScrollingNotifier.value, isTrue);

        await body.tap(finder());

        expect(body.calls, expected);
        if (expected.isEmpty) {
          expect(body.stage.metrics.midOffset, body.offset);
        }
      });
    }
  });

  group('dados mudando por baixo', () {
    testWidgets('placar novo não mexe na rolagem nem na página', (
      tester,
    ) async {
      final body = await open(tester);
      body.stage.onNextPage();
      await settleFor(tester);
      body.position.jumpTo(high + 120);
      await settleFor(tester);

      await body.update(
        changed(
          saturday,
          pages: [
            livePage(9, a: ('Nina e Carol', 15)),
            livePage(10, court: 'Quadra 2', a: ('Tati e Mel', 17)),
          ],
        ),
      );
      await settleFor(tester);

      expect(body.offset, high + 120);
      expect(body.shownMatchId, 'j10');
    });

    testWidgets('placar novo no meio da subida não derruba a folha', (
      tester,
    ) async {
      final body = await open(tester);
      await body.flickHeadUp();
      for (var i = 0; i < 6; i++) {
        await body.update(
          changed(
            saturday,
            sections: i.isEven
                ? saturday.sections.sublist(0, 2)
                : saturday.sections,
          ),
        );
        await tester.pump(const Duration(milliseconds: 40));
      }
      await settleFor(tester);

      expect(body.offset, moreOrLessEquals(high, epsilon: 0.5));
    });

    testWidgets('sai o jogo de antes: segue na página do mesmo jogo', (
      tester,
    ) async {
      final body = await open(tester);
      body.stage.onNextPage();
      await settleFor(tester);

      await body.update(changed(saturday, pages: [livePages.last]));

      expect(body.shownMatchId, 'j10');
      expect(body.stage.pageController.page, 0);
    });

    testWidgets('entra um jogo antes: segue na página do mesmo jogo', (
      tester,
    ) async {
      final body = await open(tester);

      await body.update(changed(saturday, pages: [livePage(3), ...livePages]));
      expect(body.shownMatchId, 'j9');
      await settleFor(tester);

      expect(body.shownMatchId, 'j9');
      expect(body.stage.pageController.page, 1);
    });

    testWidgets('acaba o jogo aceso: fica na página mais próxima', (
      tester,
    ) async {
      final body = await open(tester);
      body.stage.onNextPage();
      await settleFor(tester);

      await body.update(changed(saturday, pages: [livePages.first]));
      await settleFor(tester);

      expect(body.shownMatchId, 'j9');
      expect(tester.takeException(), isNull);
    });

    testWidgets('o encaixe se mantém quando o bloco laranja sai', (
      tester,
    ) async {
      final body = await open(tester);
      final without = changed(
        saturday,
        peek: ScoreboardPeek.results,
        withoutMyNext: true,
      );

      await body.update(without);
      expect(body.headTop, 460);
      await settleFor(tester);
      expect(body.headTop, 460);

      body.stage.onToggleZoom();
      await settleFor(tester);
      await body.update(saturday);
      await settleFor(tester);
      expect(body.offset, 0);

      await body.goHigh();
      await body.update(without);
      await settleFor(tester);
      expect(body.headTop, headAtHigh);
    });

    testWidgets('trocar as medidas no meio da animação termina no encaixe', (
      tester,
    ) async {
      final body = await open(tester);
      await tester.tap(find.byType(ScoreboardSheetHead));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));

      await body.update(
        changed(saturday, peek: ScoreboardPeek.results, withoutMyNext: true),
      );
      await settleFor(tester);

      expect(body.headTop, headAtHigh);
      expect(body.offset, body.stage.metrics.highOffset);
    });

    testWidgets('medidas novas na inércia da lista não perdem a posição', (
      tester,
    ) async {
      // Sem o bloco laranja nos dois, só o encaixe de baixo muda.
      final before = changed(saturday, withoutMyNext: true);
      final body = await open(tester, view: before);
      await body.goHigh();
      await tester.flingFrom(
        const Offset(195, 600),
        const Offset(0, -100),
        900,
      );
      await tester.pump(const Duration(milliseconds: 60));
      expect(body.position.isScrollingNotifier.value, isTrue);
      final depth = body.offset - high;
      expect(depth, greaterThan(40));

      await body.update(changed(before, peek: ScoreboardPeek.results));
      final newHigh = body.stage.metrics.highOffset;
      expect(newHigh, isNot(high));
      final kept = body.offset - newHigh;
      expect(kept, greaterThanOrEqualTo(depth - 1));
      await tester.pump(const Duration(milliseconds: 16));
      expect(body.offset - newHigh, greaterThanOrEqualTo(kept - 1));
      await settleFor(tester, 2500);

      expect(body.offset - newHigh, greaterThanOrEqualTo(kept - 1));
      expect(body.headTop, headAtHigh);
    });

    testWidgets('medidas novas no peteleco: a folha ainda chega ao alto', (
      tester,
    ) async {
      final body = await open(tester);
      await body.flickHeadUp();
      await tester.pump(const Duration(milliseconds: 60));
      expect(body.offset, inExclusiveRange(mid, high));

      await body.update(
        changed(saturday, peek: ScoreboardPeek.results, withoutMyNext: true),
      );
      await settleFor(tester);

      expect(body.headTop, headAtHigh);
      expect(
        body.offset,
        moreOrLessEquals(body.stage.metrics.highOffset, epsilon: 0.5),
      );
    });

    testWidgets('medidas novas na subida pelo toque: chega ao alto novo', (
      tester,
    ) async {
      final body = await open(tester);
      await tester.tap(find.byType(ScoreboardSheetHead));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(body.offset, inExclusiveRange(mid, high));

      await body.update(
        changed(saturday, peek: ScoreboardPeek.results, withoutMyNext: true),
      );
      await settleFor(tester);

      expect(body.headTop, headAtHigh);
      expect(
        body.offset,
        moreOrLessEquals(body.stage.metrics.highOffset, epsilon: 0.5),
      );
    });

    testWidgets('rolar só a lista não reconstrói palco nem cabeça', (
      tester,
    ) async {
      final body = await open(tester);
      await body.goHigh();
      ScoreboardSheetHead head() =>
          tester.widget(find.byType(ScoreboardSheetHead));
      ScoreboardTopBar bar() => tester.widget(find.byType(ScoreboardTopBar));
      final stageBefore = body.stage;
      final headBefore = head();
      final barBefore = bar();

      await body.dragSlowly(const Offset(195, 600), -200);

      expect(body.offset, greaterThan(high + 100));
      expect(identical(body.stage, stageBefore), isTrue);
      expect(identical(head(), headBefore), isTrue);
      expect(identical(bar(), barBefore), isTrue);

      await body.tap(find.byType(ScoreboardSheetHead));
      expect(identical(body.stage, stageBefore), isFalse);
      expect(body.headTop, 460);
    });

    testWidgets('girar o aparelho mantém a folha num encaixe', (tester) async {
      final body = await open(tester);

      tester.view.physicalSize = const Size(820, 1180);
      await settleFor(tester);

      expect(body.headTop, 460);
    });
  });

  group('celular deitado', () {
    Future<BodyHarness> openSideways(
      WidgetTester tester, {
      bool reduceMotion = false,
    }) => open(
      tester,
      width: 844,
      height: 390,
      top: 0,
      bottom: 21,
      reduceMotion: reduceMotion,
    );
    const headBottomSideways = 125.0 + 60;

    testWidgets('abre só com a faixa e a lista, sem ação na cabeça', (
      tester,
    ) async {
      final body = await openSideways(tester);

      expect(tester.takeException(), isNull);
      expect(body.stage.metrics.hasStage, isFalse);
      expect(body.offset, 0);
      expect(body.headTop, 125);
      expect(headBottomSideways, lessThan(body.dockTop));
      expect(
        tester.getTopLeft(find.text('Seu próximo jogo')).dy,
        inExclusiveRange(headBottomSideways, body.dockTop),
      );
      expect(
        find.bySemanticsLabel('8 de 16 jogos encerrados, 2 ao vivo'),
        findsOneWidget,
      );
      await body.goHigh();
      expect(body.offset, 0);
    });

    testWidgets('a lista rola e a linha encerrada abre a partida', (
      tester,
    ) async {
      final body = await openSideways(tester);

      await body.dragSlowly(const Offset(422, 260), -230);
      expect(body.offset, greaterThan(150));
      expect(body.headTop, 125);
      await body.tap(find.text('#8'));

      expect(body.calls, ['partida j8']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('pôr no palco e zoom não tiram a lista do lugar', (
      tester,
    ) async {
      final body = await openSideways(tester);
      await body.dragSlowly(const Offset(422, 260), -130);
      final before = body.offset;
      expect(before, greaterThan(100));

      await body.tap(find.text('#12'));
      body.stage.onToggleZoom();
      await settleFor(tester);

      expect(body.calls, ['fixar j12']);
      expect(body.offset, before);
      expect(tester.takeException(), isNull);
    });

    testWidgets('o filtro funciona e volta ao começo da lista', (tester) async {
      final body = await openSideways(tester);
      await body.dragSlowly(const Offset(422, 260), -130);

      await body.tap(find.text('Filtrar'));
      await body.tap(find.text('Meus jogos'));

      expect(body.calls, ['filtro ${ScoreboardFilterIds.mine}']);
      expect(body.offset, 0);
    });

    for (final reduceMotion in [false, true]) {
      testWidgets('puxar além do começo volta a zero, movimento reduzido: '
          '$reduceMotion', (tester) async {
        final body = await openSideways(tester, reduceMotion: reduceMotion);

        await body.dragSlowly(const Offset(422, 240), 90);

        expect(body.offset, moreOrLessEquals(0, epsilon: 0.5));
        expect(body.headTop, moreOrLessEquals(125, epsilon: 0.5));
      });
    }

    testWidgets('deitar e desvirar volta a como a tela abre', (tester) async {
      final body = await open(tester);

      tester.view.physicalSize = const Size(844, 390);
      await settleFor(tester);
      expect(body.stage.metrics.hasStage, isFalse);
      expect(body.offset, 0);
      tester.view.physicalSize = const Size(390, 844);
      await settleFor(tester);

      expect(body.headTop, 460);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tela intermediária tem meio e alto, sem placar grande', (
      tester,
    ) async {
      final body = await open(tester, height: 560, top: 0, bottom: 0);
      final metrics = body.stage.metrics;
      expect(metrics.hasStage, isTrue);
      expect(metrics.hasBigScore, isFalse);
      expect(body.headTop, metrics.mid);

      await body.goHigh();
      expect(body.headTop, metrics.high);
      body.stage.onToggleZoom();
      await settleFor(tester);
      expect(body.headTop, metrics.mid);
    });
  });

  group('barra do topo', () {
    bool isOnGold(WidgetTester tester) =>
        tester.widget<ScoreboardTopBar>(find.byType(ScoreboardTopBar)).isOnGold;

    testWidgets('na final fica escura, até a folha passar por cima', (
      tester,
    ) async {
      final body = await open(tester, view: decision);
      expect(isOnGold(tester), isTrue);
      expect(SystemChrome.latestStyle?.statusBarBrightness, Brightness.light);

      await body.goHigh();

      expect(isOnGold(tester), isFalse);
      expect(SystemChrome.latestStyle?.statusBarBrightness, Brightness.dark);
    });

    testWidgets('sem ouro usa a tinta do tema', (tester) async {
      await open(tester);

      expect(isOnGold(tester), isFalse);
    });
  });

  group('telas', () {
    for (final (name, view) in [
      ('sábado', saturday),
      ('largada', kickoff),
      ('decisão', decision),
    ]) {
      for (final size in const [
        Size(320, 568),
        Size(390, 844),
        Size(1024, 1366),
      ]) {
        testWidgets('$name no tema claro em $size, com letra grande', (
          tester,
        ) async {
          final body = await open(
            tester,
            view: view,
            width: size.width,
            height: size.height,
            textScale: 1.6,
            brightness: Brightness.light,
          );
          await body.goHigh();
          body.position.jumpTo(body.position.maxScrollExtent);
          await settleFor(tester);

          expect(tester.takeException(), isNull);
          expect(body.headTop, headAtHigh);
        });
      }
    }

    testWidgets('no tablet palco, folha e doca ficam na coluna de leitura', (
      tester,
    ) async {
      final body = await open(tester, width: 1024, height: 1366);
      const left = (1024 - 720) / 2;

      expect(tester.getTopLeft(find.byType(ScoreboardStage)).dx, left);
      expect(tester.getSize(find.byType(ScoreboardStage)).width, 720);
      expect(tester.getSize(find.byType(ScoreboardSheetHead)).width, 720);
      expect(
        tester.getSize(find.byType(ScoreboardSectionTitle).first).width,
        720,
      );
      expect(tester.getSize(find.byType(ScoreboardDock)).width, 720 - 24);
      expect(body.stage.metrics.size.width, 720);
    });

    testWidgets('o leitor de tela vai do topo ao palco, à folha e à doca', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await open(tester);

      final labels = [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          node.label,
      ];
      int at(Pattern text) => labels.indexWhere((l) => l.contains(text));

      final order = [
        at('Voltar'),
        at('Seguir o jogo 9'),
        at('Subir a folha'),
        at('Seu próximo jogo'),
        at('Partidas'),
      ];
      expect(order, everyElement(isNonNegative));
      expect(order, [...order]..sort());
      handle.dispose();
    });
  });
}
