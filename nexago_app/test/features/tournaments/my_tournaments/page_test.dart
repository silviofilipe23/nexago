import 'dart:ui' show BoxHeightStyle;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../category_scoreboard/sheet_test_support.dart';
import 'page_test_support.dart';

void main() {
  setUpAll(loadScoreboardFonts);

  Finder mark(String label) => find.descendant(
    of: find.byKey(const Key('my-tournaments-mark')),
    matching: find.text(label),
  );

  Future<PageHarness> opened(
    WidgetTester tester, [
    Future<void> Function(PageHarness page)? open,
  ]) async {
    useScreen(tester);
    final page = PageHarness(tester);
    await (open ?? (p) => p.open())(page);
    return page;
  }

  Future<void> openCall(PageHarness p, {String court = '3'}) {
    final m = quarterFinal(queue: 'on_court', court: court);
    return p.open(
      now: eventDay,
      call: nextOf(m, call: true),
      matches: [...playedToday, ...otherQuarters, m],
    );
  }

  group('palco', () {
    testWidgets('dia comum conta os dias e abre o torneio', (tester) async {
      final page = await opened(tester);
      expect(mark('9'), findsOneWidget);
      expect(mark('dias'), findsOneWidget);
      expect(find.text('Copa Verão de Beach Tennis'), findsOneWidget);
      expect(find.text('Sáb 16 e dom 17 jan, Masculino C'), findsOneWidget);
      await page.tap(find.byKey(const Key('my-tournaments-stage-open')));
      expect(page.visits.single, contains('/detail/t-copa'));
    });

    testWidgets('véspera diz Amanhã', (tester) async {
      await opened(
        tester,
        (p) =>
            p.open(now: DateTime.utc(2027, 1, 15, 15), registrations: [copa]),
      );
      expect(mark('Amanhã'), findsOneWidget);
    });

    testWidgets('no dia do evento, sem partida, diz Hoje', (tester) async {
      await opened(tester, (p) => p.open(now: eventDay, registrations: [copa]));
      expect(mark('Hoje'), findsOneWidget);
      expect(find.text('Só este torneio na agenda'), findsOneWidget);
    });

    testWidgets('sem data não inventa número', (tester) async {
      await opened(
        tester,
        (p) => p.open(
          registrations: [
            registration(
              'x',
              'Copa Sem Data',
              paid: true,
              dateLabel: 'Data a confirmar',
              // O mapper preenche a data que falta com o instante da leitura.
              start: clock,
            ),
          ],
        ),
      );
      expect(find.byKey(const Key('my-tournaments-mark')), findsNothing);
      expect(find.text('Data a confirmar, Masculino C'), findsOneWidget);
    });

    testWidgets('chamada de quadra leva à partida', (tester) async {
      final page = await opened(tester, openCall);
      expect(find.text('Chamada agora'), findsOneWidget);
      expect(mark('Quadra'), findsOneWidget);
      expect(mark('3'), findsOneWidget);
      expect(find.text('Copa Verão, quartas de final'), findsOneWidget);
      expect(find.text('1º do Grupo A'), findsOneWidget);
      expect(find.text('14:30'), findsOneWidget);
      expect(find.text('Hoje, 2 vitórias e 1 derrota'), findsOneWidget);
      expect(find.text('6×3'), findsOneWidget);
      expect(find.text('4×6'), findsOneWidget);
      await page.tap(find.text('Ir para a quadra'));
      expect(page.visits.single, contains('/live/t-copa/m9'));
    });

    testWidgets('na chamada ainda dá para abrir o torneio', (tester) async {
      final page = await opened(tester, openCall);
      await page.tap(find.byKey(const Key('my-tournaments-stage-tournament')));
      expect(page.visits.single, contains('/detail/t-copa'));
    });

    testWidgets('quadra com nome próprio vai inteira no marco', (tester) async {
      await opened(tester, (p) => openCall(p, court: 'Central'));
      expect(find.textContaining('Central'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('próxima partida mostra o horário', (tester) async {
      final page = await opened(
        tester,
        (p) => p.open(
          now: eventDay,
          next: nextOf(quarterFinal()),
          matches: [...playedToday, ...otherQuarters, quarterFinal()],
        ),
      );
      expect(find.text('Próxima partida'), findsOneWidget);
      expect(mark('14:30'), findsOneWidget);
      await page.tap(find.text('Ver a partida'));
      expect(page.visits.single, contains('/live/t-copa/m9'));
    });

    testWidgets('a chamada chega com a tela aberta', (tester) async {
      final page = await opened(tester, (p) => p.open(now: eventDay));
      expect(mark('Hoje'), findsOneWidget);
      page.courtCalls.add(nextOf(quarterFinal(queue: 'on_court'), call: true));
      await page.settle();
      expect(find.text('Chamada agora'), findsOneWidget);
    });

    testWidgets('encolhe ao rolar e o marco pousa ao lado do título', (
      tester,
    ) async {
      final page = await opened(
        tester,
        (p) => p.open(
          registrations: [
            ...everything,
            for (var i = 0; i < 6; i++)
              registration(
                'x$i',
                'Torneio $i',
                start: day(2027, 4, 10 + i),
                paid: true,
              ),
          ],
        ),
      );
      final before = tester.getRect(mark('9'));
      await page.scrollBy(450);
      final after = tester.getRect(mark('9'));
      expect(after.height, lessThan(before.height / 2));
      expect(after.right, lessThan(390 - 60));
      final search = tester.getRect(find.byIcon(Icons.search_rounded));
      expect(tester.getRect(mark('dias')).right, lessThan(search.left));
      final title = tester.getRect(find.text('Meus torneios'));
      expect(title.right, lessThan(after.left));
    });

    testWidgets('ícones da barra de status acompanham a cor', (tester) async {
      final page = await opened(tester);
      Brightness? icons() => tester
          .widgetList<AnnotatedRegion<SystemUiOverlayStyle>>(
            find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
          )
          .last
          .value
          .statusBarIconBrightness;
      expect(icons(), Brightness.dark);
      await page.goToHistory();
      expect(icons(), Brightness.light);
    });
  });

  testWidgets('trocar de fase com as animações ligadas', (tester) async {
    final page = await opened(tester, (p) => p.open(reduceMotion: false));
    await page.scrollBy(120);
    await tester.tap(find.byKey(const Key('my-tournaments-tab-completed')));
    for (var i = 0; i < 50; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.takeException(), isNull);
    }
    await page.settle();
    expect(mark('1.100'), findsOneWidget);
    expect(mark('9'), findsNothing);
    await page.tap(find.bySemanticsLabel('Buscar torneio'));
    expect(find.byType(TextField), findsOneWidget);
  });

  group('listas', () {
    testWidgets('separa o que pede ação do resto', (tester) async {
      final page = await opened(tester);
      final needs = tester.getTopLeft(find.text('Precisa de você')).dy;
      final later = tester.getTopLeft(find.text('Mais adiante')).dy;
      double y(String id) => tester.getTopLeft(page.row(id)).dy;
      expect(y('liga'), inExclusiveRange(needs, later));
      expect(y('open'), inExclusiveRange(needs, later));
      expect(y('outono'), greaterThan(later));
      expect(page.row('copa'), findsNothing);
      expect(page.action('outono'), findsNothing);
      expect(find.text('Falta parceiro'), findsOneWidget);
    });

    testWidgets('Pagar abre a etapa de pagamento', (tester) async {
      final page = await opened(tester);
      await page.tap(page.action('liga'));
      expect(page.visits.single, contains('/register/t-liga'));
      expect(page.visits.single, contains('payment'));
    });

    testWidgets('Ver dupla retoma a inscrição', (tester) async {
      final page = await opened(tester);
      expect(
        find.descendant(
          of: page.action('open'),
          matching: find.text('Ver dupla'),
        ),
        findsOneWidget,
      );
      await page.tap(page.action('open'));
      expect(page.visits.single, contains('/register/t-open'));
    });

    testWidgets('pago sem parceiro abre a etapa do parceiro', (tester) async {
      final page = await opened(
        tester,
        (p) => p.open(
          registrations: [
            registration(
              'solo',
              'Copa Solo',
              start: day(2027, 1, 20),
              paid: true,
              partnerPending: true,
            ),
          ],
        ),
      );
      await page.tap(page.action('solo'));
      expect(page.visits.single, contains('partner'));
    });

    testWidgets('torneio do palco com pendência também entra na lista', (
      tester,
    ) async {
      final page = await opened(tester, (p) => p.open(registrations: [liga]));
      expect(mark('23'), findsOneWidget);
      expect(page.action('liga'), findsOneWidget);
    });

    testWidgets('data vencida espera o encerramento, fora do palco', (
      tester,
    ) async {
      final page = await opened(
        tester,
        (p) => p.open(
          registrations: [
            copa,
            registration(
              'velho',
              'Copa Natal',
              start: day(2026, 12, 19),
              paid: true,
            ),
          ],
        ),
      );
      expect(mark('9'), findsOneWidget);
      expect(find.text('Esperando encerramento'), findsOneWidget);
      expect(page.row('velho'), findsOneWidget);
    });

    testWidgets('quem opera um torneio vai direto para ele', (tester) async {
      final page = await opened(
        tester,
        (p) => p.open(staff: const [scorerEntry]),
      );
      await page.scrollBy(600);
      await page.tap(find.text('Torneios que eu opero'));
      expect(page.visits.single, contains('/org/op-1/ops'));
    });

    testWidgets('quem opera vários escolhe na folha', (tester) async {
      final page = await opened(
        tester,
        (p) => p.open(staff: const [scorerEntry, managerEntry]),
      );
      await page.scrollBy(600);
      expect(find.text('2 torneios'), findsOneWidget);
      await page.tap(find.text('Torneios que eu opero'));
      await page.tap(find.text('Torneio da Vila'));
      expect(page.visits.single, endsWith('/org/op-2'));
    });
  });

  group('cancelar inscrição', () {
    final confirm = find.byKey(const Key('my-tournaments-confirm-cancel'));

    testWidgets('pelos três pontos, com confirmação', (tester) async {
      final page = await opened(tester);
      await page.tap(page.more('liga'));
      expect(find.text('Ver torneio'), findsOneWidget);
      await page.tap(find.text('Cancelar inscrição'));
      expect(find.text('Cancelar inscrição?'), findsOneWidget);
      expect(page.invites.cancelled, isEmpty);
      await page.tap(confirm);
      expect(page.invites.cancelled, ['liga']);
      expect(find.text('Inscrição cancelada.'), findsOneWidget);
      expect(page.row('liga'), findsNothing);
      await page.settle(6000);
    });

    testWidgets('pelo deslize, com confirmação', (tester) async {
      final page = await opened(tester);
      await tester.drag(page.row('open'), const Offset(-150, 0));
      await page.settle();
      await page.tap(find.byKey(const Key('my-tournaments-swipe-cancel-open')));
      expect(find.text('Cancelar inscrição?'), findsOneWidget);
      expect(page.invites.cancelled, isEmpty);
      await page.tap(confirm);
      expect(page.invites.cancelled, ['open']);
      expect(page.visits, isEmpty);
      await page.settle(6000);
    });

    testWidgets('funciona com as animações ligadas', (tester) async {
      final page = await opened(tester, (p) => p.open(reduceMotion: false));
      await page.tap(page.more('liga'));
      await page.tap(find.text('Cancelar inscrição'));
      await page.tap(confirm);
      expect(page.invites.cancelled, ['liga']);
      await page.settle(6000);
    });

    testWidgets('Voltar não cancela nada', (tester) async {
      final page = await opened(tester);
      await page.tap(page.more('liga'));
      await page.tap(find.text('Cancelar inscrição'));
      await page.tap(find.text('Voltar'));
      expect(page.invites.cancelled, isEmpty);
      expect(page.row('liga'), findsOneWidget);
    });

    testWidgets('com a linha aberta, tocar nela só fecha', (tester) async {
      final page = await opened(tester);
      await tester.drag(page.row('liga'), const Offset(-150, 0));
      await page.settle();
      await page.tap(page.action('liga'));
      expect(page.visits, isEmpty);
      expect(
        find.byKey(const Key('my-tournaments-swipe-cancel-liga')),
        findsNothing,
      );
    });

    testWidgets('falha do servidor avisa e mantém a inscrição', (tester) async {
      final page = await opened(tester);
      page.invites.failWith = 'Prazo encerrado.';
      await page.tap(page.more('liga'));
      await page.tap(find.text('Cancelar inscrição'));
      await page.tap(confirm);
      expect(find.text('Prazo encerrado.'), findsOneWidget);
      expect(page.row('liga'), findsOneWidget);
      await page.settle(6000);
    });

    for (final (name, paid, partial) in const [
      ('pagamento parcial', false, true),
      ('inscrição paga', true, false),
    ]) {
      testWidgets('$name não oferece cancelar', (tester) async {
        final page = await opened(
          tester,
          (p) => p.open(
            registrations: [
              copa,
              registration(
                'y',
                'Copa Y',
                start: day(2027, 2, 1),
                paid: paid,
                partial: partial,
              ),
            ],
          ),
        );
        await tester.drag(page.row('y'), const Offset(-150, 0));
        await page.settle();
        expect(find.text('Cancelar'), findsNothing);
        await page.tap(page.more('y'));
        expect(find.text('Ver torneio'), findsOneWidget);
        expect(find.text('Cancelar inscrição'), findsNothing);
      });
    }

    testWidgets('na fila, só no palco, ainda dá para cancelar', (tester) async {
      final page = await opened(tester, (p) => p.open(registrations: [outono]));
      expect(page.row('outono'), findsNothing);
      await page.tap(find.bySemanticsLabel('Mais ações de Circuito de Outono'));
      await page.tap(find.text('Cancelar inscrição'));
      await page.tap(confirm);
      expect(page.invites.cancelled, ['outono']);
      expect(find.text('Nenhum torneio marcado'), findsOneWidget);
      await page.settle(6000);
    });
  });

  group('histórico', () {
    testWidgets('troca pelo segmentado e só então lê os pódios', (
      tester,
    ) async {
      final page = await opened(tester);
      expect(page.podiumReads, 0);
      await page.goToHistory();
      expect(page.podiumReads, 1);
      expect(mark('1.100'), findsOneWidget);
      expect(find.text('título'), findsOneWidget);
      expect(find.text('pódios'), findsOneWidget);
      expect(find.text('Campeão'), findsOneWidget);
      expect(find.text('3º lugar'), findsOneWidget);
      expect(find.text('Precisa de você'), findsNothing);
      await page.tap(page.row('primavera'));
      expect(page.visits.single, contains('/detail/t-primavera'));
    });

    testWidgets('arrastar o polegar também troca', (tester) async {
      final page = await opened(tester);
      await tester.drag(
        find.byKey(const Key('my-tournaments-tab-ongoing')),
        const Offset(150, 0),
      );
      await page.settle();
      expect(mark('1.100'), findsOneWidget);
    });

    testWidgets('sem pontos, conta os torneios e não mostra travessão', (
      tester,
    ) async {
      final page = await opened(
        tester,
        (p) => p.open(points: 0, podiumList: const []),
      );
      await page.goToHistory();
      expect(mark('5'), findsOneWidget);
      expect(mark('torneios'), findsOneWidget);
      expect(find.text('—'), findsNothing);
      expect(find.text('pódios'), findsNothing);
    });

    testWidgets('vazio', (tester) async {
      final page = await opened(
        tester,
        (p) => p.open(registrations: [copa], points: 0),
      );
      await page.goToHistory();
      expect(find.text('Nenhum torneio encerrado'), findsOneWidget);
      expect(page.podiumReads, 0);
    });
  });

  group('busca', () {
    Future<PageHarness> searching(WidgetTester tester, String query) async {
      final page = await opened(tester);
      await page.tap(find.bySemanticsLabel('Buscar torneio'));
      await tester.enterText(find.byType(TextField), query);
      await page.settle();
      return page;
    }

    testWidgets('acha em andamento e histórico juntos', (tester) async {
      final page = await searching(tester, 'LIGA');
      for (final id in ['liga', 'liga2', 'liga1']) {
        expect(page.row(id), findsOneWidget);
      }
      expect(page.row('open'), findsNothing);
      await page.tap(find.bySemanticsLabel('Fechar busca'));
      expect(mark('9'), findsOneWidget);
      expect(page.row('open'), findsOneWidget);
    });

    testWidgets('ignora acento', (tester) async {
      final page = await searching(tester, 'volei');
      expect(page.row('open'), findsOneWidget);
    });

    testWidgets('sem resultado oferece explorar', (tester) async {
      final page = await searching(tester, 'maratona');
      expect(find.text('Nada com “maratona”'), findsOneWidget);
      await page.tap(find.text('Explorar torneios'));
      expect(page.visits.single, contains('/explore'));
    });

    testWidgets('voltar do sistema fecha a busca antes da tela', (
      tester,
    ) async {
      final page = await searching(tester, 'liga');
      await tester.binding.handlePopRoute();
      await page.settle();
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Meus torneios'), findsOneWidget);
    });
  });

  group('vazio, carregando e erro', () {
    testWidgets('sem inscrição convida a explorar e sugere', (tester) async {
      final page = await opened(
        tester,
        (p) => p.open(
          registrations: const [],
          discovery: [openTournament('a', 'Copa da Orla')],
          staff: const [scorerEntry],
        ),
      );
      expect(find.text('Nenhum torneio marcado'), findsOneWidget);
      expect(find.text('Torneios que eu opero'), findsOneWidget);
      await page.tap(find.text('Copa da Orla'));
      expect(page.visits.single, contains('/detail/a'));
    });

    testWidgets('carregando não mostra vazio', (tester) async {
      await opened(tester, (p) => p.open(pending: true));
      expect(find.text('Nenhum torneio marcado'), findsNothing);
      expect(find.bySemanticsLabel('Carregando seus torneios'), findsOneWidget);
    });

    testWidgets('erro tenta de novo', (tester) async {
      final page = await opened(tester, (p) => p.open(error: 'sem rede'));
      expect(find.text('Não foi possível carregar'), findsOneWidget);
      page.error = null;
      await page.tap(find.text('Tentar de novo'));
      expect(mark('9'), findsOneWidget);
    });

    testWidgets('voltar sem histórico cai em Descobrir', (tester) async {
      final page = await opened(tester);
      await page.tap(find.bySemanticsLabel('Voltar'));
      expect(find.text('destino discover'), findsOneWidget);
    });
  });

  group('cabe na tela', () {
    final longName = registration(
      'longo',
      'Campeonato Brasiliense Interclubes de Beach Tennis de Verão',
      start: day(2027, 1, 30),
      place: 'Associação Atlética do Setor de Clubes Sul · Brasília',
      category: 'Masculino Intermediário 40+',
      status: 'Pagamento pendente',
      team: 'Os Invencíveis do Lago Sul',
    );
    for (final (width, height, scale) in const [
      (320.0, 568.0, 1.0),
      (320.0, 568.0, 1.3),
      (375.0, 667.0, 1.3),
      (390.0, 844.0, 1.0),
      (390.0, 844.0, 2.0),
      (430.0, 932.0, 1.0),
      (820.0, 1180.0, 1.0),
      (844.0, 390.0, 1.0),
    ]) {
      for (final brightness in Brightness.values) {
        testWidgets(
          '${width.toInt()}×${height.toInt()} ${scale}x $brightness',
          (tester) async {
            useScreen(
              tester,
              width: width,
              height: height,
              top: 20,
              bottom: 0,
              textScale: scale,
            );
            final page = PageHarness(tester);
            final court = quarterFinal(queue: 'on_court');
            await page.open(
              brightness: brightness,
              registrations: [longName, ...everything],
            );
            await page.goToHistory();
            await page.tap(find.bySemanticsLabel('Buscar torneio'));
            await page.tap(find.bySemanticsLabel('Fechar busca'));

            // A chamada não pode encostar no número da quadra.
            await tester.pumpWidget(const SizedBox());
            final called = PageHarness(tester);
            await called.open(
              brightness: brightness,
              now: eventDay,
              call: nextOf(court, call: true),
              matches: [...playedToday, ...otherQuarters, court],
            );
            expect(
              tester.getRect(find.text('Chamada agora')).right,
              lessThanOrEqualTo(tester.getRect(mark('3')).left),
            );
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  });

  group('nome longo aparece inteiro em até duas linhas', () {
    /// Todo parágrafo com [text] na tela, sem reticência e em até 2 linhas.
    void expectWhole(WidgetTester tester, String text, {required int count}) {
      final found = find.text(text);
      expect(found, findsNWidgets(count));
      for (final element in found.evaluate()) {
        final paragraph = element.renderObject! as RenderParagraph;
        expect(paragraph.didExceedMaxLines, isFalse);
        final tops = paragraph
            .getBoxesForSelection(
              TextSelection(baseOffset: 0, extentOffset: text.length),
              boxHeightStyle: BoxHeightStyle.max,
            )
            .map((box) => box.top.round())
            .toSet();
        expect(tops.length, lessThanOrEqualTo(2));
      }
    }

    for (final (width, height, scale) in const [
      (320.0, 1400.0, 1.0),
      (320.0, 1400.0, 1.3),
      (390.0, 1400.0, 1.0),
      (390.0, 1400.0, 1.3),
    ]) {
      final size = '${width.toInt()} px, ${scale}x';

      testWidgets('contagem, lista e histórico em $size', (tester) async {
        useScreen(tester, width: width, height: height, textScale: scale);
        final page = PageHarness(tester);
        await page.open(registrations: longNames);
        expectWhole(tester, circuit, count: 2);

        final stage = find.byKey(const Key('my-tournaments-stage-open'));
        final name = find.descendant(of: stage, matching: find.text(circuit));
        final arrow = find.descendant(
          of: stage,
          matching: find.byIcon(Icons.arrow_forward_rounded),
        );
        expect(
          tester.getRect(name).bottom,
          lessThanOrEqualTo(tester.getCenter(arrow).dy - 28),
        );
        for (final line in ['Sáb 16 e dom 17 jan', 'Masculino Intermediário']) {
          expectWhole(tester, line, count: 1);
        }

        await page.goToHistory();
        expectWhole(tester, circuit, count: 2);
        expect(tester.takeException(), isNull);
      });

      testWidgets('sugestão em $size', (tester) async {
        useScreen(tester, width: width, height: height, textScale: scale);
        await PageHarness(tester).open(
          registrations: const [],
          discovery: [openTournament('a', circuit)],
        );
        expectWhole(tester, circuit, count: 1);
        expect(tester.takeException(), isNull);
      });

      testWidgets('chamada em $size', (tester) async {
        useScreen(tester, width: width, height: height, textScale: scale);
        final court = quarterFinal(queue: 'on_court');
        await PageHarness(tester).open(
          now: eventDay,
          call: nextOf(court, call: true, name: circuit),
          matches: [...playedToday, ...otherQuarters, court],
        );
        final notice = find.byKey(const Key('my-tournaments-stage-tournament'));
        final name = find.descendant(of: notice, matching: find.text(circuit));
        expect(name, findsOneWidget);
        expect(
          tester.renderObject<RenderParagraph>(name).didExceedMaxLines,
          isFalse,
        );
        expect(
          tester.getRect(notice).right,
          lessThanOrEqualTo(tester.getRect(mark('3')).left),
        );
        expect(
          find.descendant(of: notice, matching: find.text('Quartas de final')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('o palco alto encolhe sem estouro', (tester) async {
      useScreen(tester, width: 320, height: 568, textScale: 1.3);
      final page = PageHarness(tester);
      await page.open(registrations: [...longNames, ...everything]);
      for (var i = 0; i < 12; i++) {
        await tester.drag(
          find.byType(CustomScrollView).first,
          const Offset(0, -40),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
    });
  });

  testWidgets('alvos de toque têm 48 px e rótulo', (tester) async {
    final semantics = tester.ensureSemantics();
    await opened(tester);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    semantics.dispose();
  });
}
