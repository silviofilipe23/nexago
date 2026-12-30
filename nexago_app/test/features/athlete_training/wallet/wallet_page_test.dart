import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../athlete/class_ticket/class_ticket_test_support.dart'
    show setUpClassTicketTests;
import 'wallet_fixtures.dart';
import 'wallet_test_support.dart';

const _today = 'a-2026-12-28';

void main() {
  setUpAll(setUpClassTicketTests);

  Future<void> waitHold(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await settleWallet(tester);
  }

  group('pilha', () {
    testWidgets('a próxima aula vem à frente, com as outras atrás', (
      tester,
    ) async {
      await pumpWallet(tester, server: FakeWalletServer.full());
      expect(find.text('19 PRÓXIMAS · 10 A CONFIRMAR'), findsOneWidget);
      expect(walletKey('training-row-going-$_today'), findsOneWidget);
      expect(walletKey('training-classes-edge-a-2026-12-30'), findsOneWidget);
    });

    testWidgets('passar para o lado troca o ingresso e "Hoje" volta', (
      tester,
    ) async {
      await pumpWallet(tester, server: FakeWalletServer.full());
      await tester.drag(
        walletKey('training-classes-row-$_today'),
        const Offset(-200, 0),
      );
      await settleWallet(tester);
      expect(find.text('2 DE 19'), findsOneWidget);
      expect(find.text('AGUARDANDO O PROFESSOR'), findsOneWidget);
      await tapWallet(tester, 'training-classes-first');
      expect(walletKey('training-row-going-$_today'), findsOneWidget);
    });

    testWidgets('tocar numa borda traz a aula à frente', (tester) async {
      await pumpWallet(tester, server: FakeWalletServer.full());
      await tapWallet(tester, 'training-classes-edge-a-2027-01-04');
      expect(find.text('5 DE 19'), findsOneWidget);
      await tapWallet(tester, 'training-row-status-a-2027-01-04');
      expect(find.text('reposição cr1'), findsOneWidget);
    });

    testWidgets('na última, diz que acabou', (tester) async {
      await pumpWallet(
        tester,
        server: FakeWalletServer(
          classes: [walletClass('2026-12-28'), walletClass('2026-12-30')],
        ),
      );
      expect(find.text('Última aula marcada'), findsNothing);
      await tapWallet(tester, 'training-classes-edge-a-2026-12-30');
      expect(find.text('Última aula marcada'), findsOneWidget);
    });

    testWidgets('com o check-in aberto, o canhoto leva ao check-in', (
      tester,
    ) async {
      await pumpWallet(
        tester,
        server: FakeWalletServer.full(),
        clock: () => walletCheckInNow,
      );
      await tapWallet(tester, 'training-row-checkin-$_today');
      expect(find.text('check-in $_today'), findsOneWidget);
    });

    testWidgets('a hora do check-in chega com a tela aberta', (tester) async {
      var now = walletNow;
      await pumpWallet(
        tester,
        server: FakeWalletServer.full(),
        clock: () => now,
      );
      expect(walletKey('training-row-checkin-$_today'), findsNothing);
      now = walletCheckInNow;
      await tester.pump(const Duration(seconds: 20));
      await settleWallet(tester);
      expect(walletKey('training-row-checkin-$_today'), findsOneWidget);
    });
  });

  group('respostas', () {
    testWidgets('"Vou" carimba na hora e só depois vai ao servidor', (
      tester,
    ) async {
      final server = FakeWalletServer.full();
      await pumpWallet(tester, server: server);
      await tapWallet(tester, 'training-row-going-$_today');
      expect(find.text('PRESENÇA CONFIRMADA'), findsOneWidget);
      expect(walletKey('training-classes-undo'), findsOneWidget);
      expect(server.calls, isEmpty);
      await waitHold(tester);
      expect(server.calls, ['$_today going']);
      expect(walletKey('training-classes-undo'), findsNothing);
      expect(find.text('PRESENÇA CONFIRMADA'), findsOneWidget);
      expect(find.text('19 PRÓXIMAS · 9 A CONFIRMAR'), findsOneWidget);
    });

    testWidgets('desfazer volta a perguntar e não manda nada', (tester) async {
      final server = FakeWalletServer.full();
      await pumpWallet(tester, server: server);
      await tapWallet(tester, 'training-row-going-$_today');
      await tapWallet(tester, 'training-classes-undo');
      await waitHold(tester);
      expect(walletKey('training-row-going-$_today'), findsOneWidget);
      expect(server.calls, isEmpty);
    });

    testWidgets('se o servidor recusa, volta a perguntar e diz por quê', (
      tester,
    ) async {
      final server = FakeWalletServer.full()..failing.add(_today);
      await pumpWallet(tester, server: server);
      await tapWallet(tester, 'training-row-going-$_today');
      await waitHold(tester);
      expect(find.text('Esta aula já começou.'), findsOneWidget);
      expect(walletKey('training-row-going-$_today'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await settleWallet(tester);
      expect(find.text('Esta aula já começou.'), findsNothing);
    });

    testWidgets('sair da tela não perde o "Vou"', (tester) async {
      final server = FakeWalletServer.full();
      await pumpWallet(tester, server: server);
      await tapWallet(tester, 'training-row-going-$_today');
      await tapWallet(tester, 'training-classes-back');
      expect(find.text('treinos'), findsOneWidget);
      expect(server.calls, ['$_today going']);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('ir para segundo plano manda o "Vou" na hora', (tester) async {
      final server = FakeWalletServer.full();
      await pumpWallet(tester, server: server);
      await tapWallet(tester, 'training-row-going-$_today');
      // A central de notificações por cima não encerra o "Desfazer".
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await settleWallet(tester);
      expect(server.calls, isEmpty);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await settleWallet(tester);
      expect(server.calls, ['$_today going']);
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settleWallet(tester);
    });

    testWidgets('a falha de uma aula espera o "Desfazer" da outra', (
      tester,
    ) async {
      final server = FakeWalletServer.full()..failing.add(_today);
      await pumpWallet(tester, server: server);
      await tapWallet(tester, 'training-row-going-$_today');
      await tapWallet(tester, 'training-classes-toggle');
      await tapWallet(tester, 'training-list-stub-a-2027-01-05');
      expect(walletKey('training-classes-undo'), findsOneWidget);
      expect(find.text('Esta aula já começou.'), findsNothing);
      await waitHold(tester);
      expect(find.text('Esta aula já começou.'), findsOneWidget);
      expect(server.calls, ['$_today going', 'a-2027-01-05 going']);
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets('"Não vou" abre a folha já e só é enviado depois do "Vou"', (
      tester,
    ) async {
      final server = FakeWalletServer.full();
      final sent = server.waiting[_today] = Completer<void>();
      await pumpWallet(tester, server: server);
      await tapWallet(tester, 'training-row-going-$_today');
      await tapWallet(tester, 'training-row-change-$_today');
      await tapWallet(tester, 'training-row-not-going-$_today');
      expect(walletKey('training-not-going-sheet'), findsOneWidget);
      await tapWallet(tester, 'training-not-going-notify');
      expect(server.calls, ['$_today going']);
      sent.complete();
      await settleWallet(tester);
      expect(server.calls, ['$_today going', '$_today not_going']);
    });

    testWidgets('sem conseguir reler a agenda, a presença continua dada', (
      tester,
    ) async {
      final server = FakeWalletServer.full();
      await pumpWallet(tester, server: server);
      server.agendaFails = true;
      await tapWallet(tester, 'training-row-going-$_today');
      await waitHold(tester);
      expect(server.calls, ['$_today going']);
      expect(find.text('PRESENÇA CONFIRMADA'), findsOneWidget);
    });

    testWidgets('com leitor de tela, há mais tempo para desfazer', (
      tester,
    ) async {
      final server = FakeWalletServer.full();
      await pumpWallet(tester, server: server, isSpoken: true);
      await tapWallet(tester, 'training-row-going-$_today');
      await waitHold(tester);
      expect(server.calls, isEmpty);
      await tester.pump(const Duration(seconds: 15));
      await settleWallet(tester);
      expect(server.calls, ['$_today going']);
    });

    testWidgets('a aula que acaba com a tela aberta vai para o histórico', (
      tester,
    ) async {
      var now = walletNow;
      await pumpWallet(
        tester,
        server: FakeWalletServer(classes: [walletClass('2026-12-28')]),
        clock: () => now,
      );
      now = walletNow.add(const Duration(hours: 6));
      await tester.pump(const Duration(seconds: 20));
      await settleWallet(tester);
      await tapWallet(tester, 'training-classes-tab-history');
      expect(find.text('Realizada'), findsOneWidget);
    });
  });

  group('lista', () {
    Future<FakeWalletServer> open(WidgetTester tester) async {
      final server = FakeWalletServer.full();
      await pumpWallet(tester, server: server);
      await tapWallet(tester, 'training-classes-toggle');
      return server;
    }

    testWidgets('"Vou nas 2" confirma a semana toda de uma vez', (
      tester,
    ) async {
      final server = await open(tester);
      await tester.tap(find.text('Vou nas 2').first);
      await settleWallet(tester);
      expect(find.text('2 presenças confirmadas'), findsOneWidget);
      await waitHold(tester);
      expect(server.calls, ['a-2027-01-05 going', 'a-2027-01-06 going']);
    });

    testWidgets('tocar na linha traz a aula para a frente da pilha', (
      tester,
    ) async {
      await open(tester);
      await tapWallet(tester, 'training-list-row-c-2027-01-02');
      expect(find.text('4 DE 19'), findsOneWidget);
      expect(find.text('Local diferente nesta aula'), findsOneWidget);
    });

    testWidgets('o canhoto da linha confirma sem sair da lista', (
      tester,
    ) async {
      final server = await open(tester);
      await tapWallet(tester, 'training-list-stub-$_today');
      await waitHold(tester);
      expect(server.calls, ['$_today going']);
      expect(walletKey('training-classes-list'), findsOneWidget);
    });
  });

  group('filtro e histórico', () {
    testWidgets('filtra por professor e volta para todos', (tester) async {
      await pumpWallet(tester, server: FakeWalletServer.full());
      await tapWallet(tester, 'training-classes-filter');
      expect(find.text('Renato Dias'), findsOneWidget);
      await tapWallet(tester, 'training-filter-Paula');
      expect(find.text('COM PAULA · 2 PRÓXIMAS'), findsOneWidget);
      await tapWallet(tester, 'training-classes-filter');
      await tapWallet(tester, 'training-filter-all');
      expect(find.text('19 PRÓXIMAS · 10 A CONFIRMAR'), findsOneWidget);
    });

    testWidgets('a cartela abre no mês atual e troca de mês e de aula', (
      tester,
    ) async {
      await pumpWallet(tester, server: FakeWalletServer.full());
      await tapWallet(tester, 'training-classes-tab-history');
      expect(find.text('57 AULAS EM 6 MESES'), findsOneWidget);
      expect(find.text('Dezembro'), findsOneWidget);
      await tapWallet(tester, 'training-history-cell-a-2026-12-16');
      expect(walletKey('training-classes-row-a-2026-12-16'), findsOneWidget);
      expect(find.text('Falta'), findsOneWidget);
      await tapWallet(tester, 'training-history-month-2026-11');
      expect(find.text('Novembro'), findsOneWidget);
    });
  });

  group('com movimento', () {
    testWidgets('passar, responder, abrir a lista e puxar a pilha', (
      tester,
    ) async {
      await pumpWallet(tester, server: FakeWalletServer.full(), still: false);
      final front = walletKey('training-classes-row-$_today');
      // Soltar antes da metade devolve o ingresso.
      await tester.drag(front, const Offset(-40, 0));
      await settleWallet(tester);
      expect(find.text('19 PRÓXIMAS · 10 A CONFIRMAR'), findsOneWidget);
      await tapWallet(tester, 'training-row-going-$_today');
      expect(find.text('PRESENÇA CONFIRMADA'), findsOneWidget);
      await tester.drag(front, const Offset(0, 160));
      await settleWallet(tester);
      expect(walletKey('training-classes-list'), findsOneWidget);
      await tapWallet(tester, 'training-classes-toggle');
      // O aviso com "Desfazer" ocupa o lugar do subtítulo.
      await waitHold(tester);
      await tester.fling(front, const Offset(-120, 0), 900);
      await settleWallet(tester);
      expect(find.text('2 DE 19'), findsOneWidget);
    });

    testWidgets('o mês desliza para o lado', (tester) async {
      await pumpWallet(tester, server: FakeWalletServer.full(), still: false);
      await tapWallet(tester, 'training-classes-tab-history');
      await tester.drag(find.text('Dezembro'), const Offset(200, 0));
      await settleWallet(tester);
      expect(find.text('Novembro'), findsOneWidget);
      expect(find.text('Dezembro'), findsNothing);
    });

    testWidgets('a pilha encolhe com a última à frente', (tester) async {
      final server = FakeWalletServer(
        classes: [walletClass('2026-12-28'), walletClass('2026-12-30')],
      );
      await pumpWallet(tester, server: server, still: false);
      await tapWallet(tester, 'training-classes-edge-a-2026-12-30');
      server.classes = [server.classes.first];
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settleWallet(tester);
      expect(walletKey('training-row-going-$_today'), findsOneWidget);
      expect(find.text('1 PRÓXIMA · 1 A CONFIRMAR'), findsOneWidget);
    });
  });

  group('estados', () {
    testWidgets('sem próximas, mostra a última e leva ao histórico', (
      tester,
    ) async {
      await pumpWallet(
        tester,
        server: FakeWalletServer(history: walletHistory()),
      );
      expect(find.text('Qua 23 dez · 19:00'), findsOneWidget);
      await tapWallet(tester, 'training-classes-see-history');
      expect(find.text('Dezembro'), findsOneWidget);
    });

    testWidgets('quem nunca treinou vê como funciona', (tester) async {
      await pumpWallet(tester, server: FakeWalletServer());
      expect(walletKey('training-classes-empty'), findsOneWidget);
      expect(walletKey('training-classes-see-history'), findsNothing);
      expect(walletKey('training-classes-toggle'), findsNothing);
    });

    testWidgets('histórico que não carregou não trava a tela', (tester) async {
      await pumpWallet(
        tester,
        server: FakeWalletServer.full(),
        historyFails: true,
      );
      await tapWallet(tester, 'training-classes-tab-history');
      expect(walletKey('training-classes-loading'), findsNothing);
      expect(find.text('Dezembro'), findsOneWidget);
    });

    testWidgets('carregando', (tester) async {
      await pumpWallet(tester, server: FakeWalletServer(), isLoading: true);
      expect(walletKey('training-classes-loading'), findsOneWidget);
    });

    testWidgets('carregando cabe deitado com fonte 2', (tester) async {
      await pumpWallet(
        tester,
        server: FakeWalletServer(),
        isLoading: true,
        size: const Size(568, 320),
        safeArea: const EdgeInsets.only(top: 24, bottom: 21),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
    });

    for (final (size, scale) in const [
      (Size(320, 568), 1.0),
      (Size(320, 568), 2.0),
      (Size(390, 844), 1.3),
      (Size(390, 844), 2.0),
      (Size(844, 390), 1.0),
      (Size(1024, 1366), 1.0),
    ]) {
      testWidgets('nomes longos cabem em $size com fonte $scale', (
        tester,
      ) async {
        final long = [
          for (final day in ['28', '29', '30'])
            walletClass(
              '2026-12-$day',
              name: 'Vôlei de Praia Intermediário Avançado Turma Especial',
              teacher: 'Maximiliano Albuquerque Vasconcelos',
              arena: 'Arena Esportiva Jardim Goiás Beach Club',
              court: 'Quadra Principal Coberta',
              kind: day == '29' ? 'makeup' : 'regular',
              rsvp: day == '30' ? 'going' : null,
            ),
        ];
        await pumpWallet(
          tester,
          server: FakeWalletServer(
            classes: long,
            history: walletHistory(),
            centers: [walletCenter()],
          ),
          size: size,
          safeArea: const EdgeInsets.only(top: 20),
          textScale: scale,
        );
        await tapWallet(tester, 'training-classes-toggle');
        await tapWallet(tester, 'training-classes-tab-history');
        expect(tester.takeException(), isNull);
      });
    }
  });
}
