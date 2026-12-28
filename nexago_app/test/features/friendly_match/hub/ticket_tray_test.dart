import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/friendly_match/presentation/widgets/hub_ticket/ticket_card.dart';

import '../../tournaments/category_scoreboard/sheet_test_support.dart';
import 'ticket_test_support.dart';
import 'ticket_view_fixtures.dart';

void main() {
  setUpAll(loadScoreboardFonts);

  const trayWidth = 160.0;
  final day = find.text('Hoje');

  Future<TicketTaps> open(
    WidgetTester tester, {
    bool busy = false,
    bool reduceMotion = false,
  }) async {
    final taps = TicketTaps();
    await pumpTicket(
      tester,
      taps.ticket(dudaTicket, busy: busy),
      reduceMotion: reduceMotion,
    );
    return taps;
  }

  Future<void> drag(WidgetTester tester, double dx, {Finder? from}) async {
    await tester.timedDrag(
      from ?? day,
      Offset(dx, 0),
      const Duration(milliseconds: 300),
      warnIfMissed: false,
    );
    await settle(tester);
  }

  double shift(WidgetTester tester, double closed) =>
      tester.getTopLeft(day).dx - closed;

  testWidgets('arrasto para a direita deixa a bandeja aberta', (tester) async {
    final taps = await open(tester);
    final closed = tester.getTopLeft(day).dx;
    expect(find.text('Aceitar'), findsNothing);

    await drag(tester, 110);

    expect(shift(tester, closed), trayWidth);
    expect(find.text('Aceitar'), findsOneWidget);
    expect(find.text('Recusar'), findsNWidgets(2));
    expect((taps.open, taps.accept, taps.decline), (0, 0, 0));
  });

  testWidgets('arrasto curto volta para o lugar', (tester) async {
    await open(tester);
    final closed = tester.getTopLeft(day).dx;

    await drag(tester, 45);

    expect(shift(tester, closed), 0);
    expect(find.text('Aceitar'), findsNothing);
  });

  testWidgets('arrasto longo resiste e não aceita sozinho', (tester) async {
    final taps = await open(tester);
    final closed = tester.getTopLeft(day).dx;

    final gesture = await tester.startGesture(tester.getCenter(day));
    for (var i = 0; i < 30; i++) {
      await gesture.moveBy(const Offset(10, 0));
    }
    await tester.pump();
    expect(shift(tester, closed), inExclusiveRange(trayWidth, trayWidth + 36));

    await gesture.up();
    await settle(tester);
    expect(shift(tester, closed), trayWidth);
    expect((taps.open, taps.accept, taps.decline), (0, 0, 0));
  });

  testWidgets('arrasto para a esquerda fecha a bandeja aberta', (tester) async {
    await open(tester);
    final closed = tester.getTopLeft(day).dx;
    await drag(tester, 110);

    await drag(tester, -90);

    expect(shift(tester, closed), 0);
  });

  testWidgets('tocar no bilhete aberto só fecha a bandeja', (tester) async {
    final taps = await open(tester);
    final closed = tester.getTopLeft(day).dx;

    for (final target in [day, find.text('Aceitar convite')]) {
      await drag(tester, 110);
      final visible = tester.getRect(target).centerLeft + const Offset(4, 0);
      await tester.tapAt(visible);
      await settle(tester);
      expect(shift(tester, closed), 0);
    }

    expect((taps.open, taps.accept), (0, 0));
  });

  testWidgets('tocar fora fecha a bandeja', (tester) async {
    await open(tester);
    final closed = tester.getTopLeft(day).dx;
    await drag(tester, 110);

    await tester.tapAt(const Offset(200, 800));
    await settle(tester);

    expect(shift(tester, closed), 0);
  });

  testWidgets('as bolas respondem e fecham a bandeja', (tester) async {
    final taps = await open(tester);
    final closed = tester.getTopLeft(day).dx;

    await drag(tester, 110);
    await tester.tap(find.text('Aceitar'));
    await settle(tester);
    expect((taps.accept, taps.decline, taps.open), (1, 0, 0));
    expect(shift(tester, closed), 0);

    await drag(tester, 110);
    await tester.tap(find.text('Recusar').first);
    await settle(tester);
    expect((taps.accept, taps.decline, taps.open), (1, 1, 0));
    expect(shift(tester, closed), 0);
  });

  testWidgets('não abre ocupado, já aceito nem fora de Recebidos', (
    tester,
  ) async {
    final taps = await open(tester, busy: true);
    final closed = tester.getTopLeft(day).dx;
    await drag(tester, 110);
    expect(shift(tester, closed), 0);

    await pumpTicket(
      tester,
      taps.ticket(dudaTicket, phase: InviteTicketPhase.confirmed),
    );
    await drag(tester, 110);
    expect(shift(tester, closed), 0);

    await pumpTicket(tester, taps.ticket(waitingTicket));
    await drag(tester, 110);
    expect(shift(tester, closed), 0);
  });

  testWidgets('ficar ocupado fecha a bandeja aberta', (tester) async {
    final taps = await open(tester);
    final closed = tester.getTopLeft(day).dx;
    await drag(tester, 110);

    await pumpTicket(tester, taps.ticket(dudaTicket, busy: true));
    await settle(tester);

    expect(shift(tester, closed), 0);
  });

  testWidgets('a bandeja fica fora da leitura de tela', (tester) async {
    final handle = tester.ensureSemantics();
    await open(tester);

    await drag(tester, 110);

    expect(find.bySemanticsLabel('Aceitar'), findsNothing);
    expect(find.bySemanticsLabel('Recusar'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('com movimento reduzido assenta sem animar', (tester) async {
    await open(tester, reduceMotion: true);
    final closed = tester.getTopLeft(day).dx;

    await tester.drag(day, const Offset(140, 0));
    await tester.pump();

    expect(shift(tester, closed), trayWidth);
    expect(tester.hasRunningAnimations, isFalse);
  });

  group('dentro do pager', () {
    late PageController pages;

    Future<void> openPager(WidgetTester tester, TicketTaps taps) async {
      pages = PageController();
      addTearDown(pages.dispose);
      useScreen(tester);
      await tester.pumpWidget(
        ticketScope(
          child: scoreboardApp(
            PageView(
              controller: pages,
              children: [
                ListView(
                  padding: const EdgeInsets.all(listMargin),
                  children: [
                    taps.ticket(dudaTicket),
                    taps.ticket(caioTicket),
                    taps.ticket(leoTicket),
                  ],
                ),
                const Center(child: Text('Enviados')),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('arrastar para a esquerda troca de página', (tester) async {
      final taps = TicketTaps();
      await openPager(tester, taps);

      await drag(tester, -250);

      expect(pages.page, 1);
      expect(find.text('Enviados'), findsOneWidget);
      expect((taps.open, taps.accept, taps.decline), (0, 0, 0));
    });

    testWidgets('arrastar para a direita abre a bandeja sem mudar de página', (
      tester,
    ) async {
      await openPager(tester, TicketTaps());
      final closed = tester.getTopLeft(day).dx;

      await drag(tester, 120);

      expect(pages.page, 0);
      expect(shift(tester, closed), trayWidth);
    });

    testWidgets('com a bandeja aberta, a esquerda fecha e a página fica', (
      tester,
    ) async {
      await openPager(tester, TicketTaps());
      final closed = tester.getTopLeft(day).dx;
      await drag(tester, 120);

      await drag(tester, -120);

      expect(pages.page, 0);
      expect(shift(tester, closed), 0);
    });

    testWidgets('com a bandeja fechada de novo, a esquerda troca de página', (
      tester,
    ) async {
      await openPager(tester, TicketTaps());
      await drag(tester, 120);
      await drag(tester, -120);

      await drag(tester, -250);

      expect(pages.page, 1);
    });

    testWidgets('mexer em outro bilhete fecha a bandeja', (tester) async {
      await openPager(tester, TicketTaps());
      final closed = tester.getTopLeft(day).dx;
      await drag(tester, 120);

      await tester.drag(find.text('Amanhã'), const Offset(0, 5));
      await settle(tester);

      expect(shift(tester, closed), 0);
    });

    testWidgets('a lista ainda rola na vertical sobre o bilhete', (
      tester,
    ) async {
      await openPager(tester, TicketTaps());
      final top = tester.getTopLeft(day).dy;

      await tester.drag(day, const Offset(0, -60));
      await settle(tester);

      expect(tester.getTopLeft(day).dy, lessThan(top));
    });
  });
}
