import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete_training/infrastructure/class_presence_repository.dart';

import '../../athlete/class_ticket/class_ticket_test_support.dart';
import 'makeup_fixtures.dart';
import 'makeup_test_support.dart';

void main() {
  setUpAll(setUpClassTicketTests);

  testWidgets('abre na sugerida e marca; a tela vira o comprovante', (
    tester,
  ) async {
    final server = await pumpMakeup(tester);
    expect(find.text('Sábados'), findsOneWidget);
    expect(find.text('30 dias'), findsOneWidget);

    await tapMakeup(tester, 'submit');
    expect(server.calls, ['book cr1 c4-2027-01-02']);
    expect(find.text('Reposição marcada'), findsOneWidget);
    expect(find.text('Sábado, 2 jan'), findsOneWidget);
    expect(find.text('Da aula de seg, 28 dez'), findsOneWidget);
    expect(makeupKey('directions'), findsOneWidget);
    expect(makeupKey('calendar'), findsOneWidget);

    await tapMakeup(tester, 'submit');
    expect(find.text('minhas aulas'), findsOneWidget);
  });

  testWidgets('vindo de outra tela, "Ver minhas aulas" abre a lista', (
    tester,
  ) async {
    await pumpMakeup(
      tester,
      isFromClasses: false,
      server: FakeMakeupServer(credits: const []),
    );
    expect(makeupKey('no-credit'), findsOneWidget);
    await tapMakeup(tester, 'submit');
    expect(find.text('minhas aulas'), findsOneWidget);
  });

  testWidgets('abrir outra turma já escolhe a próxima com vaga', (
    tester,
  ) async {
    await pumpMakeup(tester, still: false);
    await tapMakeup(tester, 'class-c2');
    expect(find.text('Terças e quintas'), findsOneWidget);
    expect(find.text('Repor em Qui 7 · 19:00'), findsOneWidget);
    await tapMakeup(tester, 'option-c2-2027-01-12');
    expect(find.text('Repor em Ter 12 · 19:00'), findsOneWidget);
  });

  testWidgets('puxar o cartão abre; um puxão curto volta', (tester) async {
    await pumpMakeup(tester, still: false);
    Future<void> pull(double by) async {
      await tester.timedDrag(
        makeupKey('class-c2'),
        Offset(0, by),
        const Duration(seconds: 1),
      );
      await settleTicket(tester);
    }

    await pull(-50);
    expect(find.text('Repor em Sáb 2 · 09:00'), findsOneWidget);
    expect(makeupKey('class-c2'), findsOneWidget);

    await pull(-200);
    expect(find.text('Repor em Qui 7 · 19:00'), findsOneWidget);
    expect(makeupKey('class-c4'), findsOneWidget);
  });

  testWidgets('puxar para o lado contrário não abre', (tester) async {
    await pumpMakeup(tester, still: false);
    await tester.drag(makeupKey('class-c2'), const Offset(0, 120));
    await settleTicket(tester);
    expect(find.text('Repor em Sáb 2 · 09:00'), findsOneWidget);
  });

  testWidgets('lotada: fila, crédito continua, e volta para a sugerida', (
    tester,
  ) async {
    final server = await pumpMakeup(tester);
    await tapMakeup(tester, 'class-c2');
    await tapMakeup(tester, 'option-c2-2026-12-29');
    expect(find.text('Lotada. Entre na fila da turma'), findsOneWidget);
    expect(find.text('Ter 29 · 19:00 está lotada'), findsOneWidget);

    await tapMakeup(tester, 'submit');
    expect(server.calls, ['waitlist cr1 c2']);
    expect(find.text('Você entrou na fila'), findsOneWidget);

    await tapMakeup(tester, 'submit');
    expect(find.text('Repor em Sáb 2 · 09:00'), findsOneWidget);
    expect(find.text('Você está na fila'), findsOneWidget);
  });

  testWidgets('tudo lotado: abre pronta para a fila', (tester) async {
    await pumpMakeup(
      tester,
      server: FakeMakeupServer(
        options: [makeupOption('c4', '2027-01-02', spots: 0)],
      ),
    );
    expect(find.text('Entrar na fila da turma'), findsOneWidget);
    await tapMakeup(tester, 'submit');
    expect(find.text('Ver minhas aulas'), findsOneWidget);
  });

  testWidgets('a vaga acabou: avisa e recarrega sem trocar a escolha', (
    tester,
  ) async {
    final server = await pumpMakeup(tester);
    server
      ..failure = const ClassPresenceException('A aula está sem vaga.')
      ..options = [
        makeupOption('c4', '2027-01-02', spots: 0),
        makeupOption('c2', '2027-01-07'),
      ];
    await tapMakeup(tester, 'submit');
    expect(find.text('A aula está sem vaga. Escolha outra.'), findsOneWidget);
    expect(find.text('Sáb 2 · 09:00 está lotada'), findsOneWidget);

    await tapMakeup(tester, 'class-c2');
    expect(makeupKey('error'), findsNothing);
  });

  testWidgets('falha inesperada não prende a tela nem mostra o erro cru', (
    tester,
  ) async {
    final server = await pumpMakeup(tester);
    server.failure = const FormatException('boom');
    await tapMakeup(tester, 'submit');
    expect(find.textContaining('boom'), findsNothing);
    expect(
      find.textContaining('Não foi possível marcar a reposição'),
      findsOneWidget,
    );
    server.failure = null;
    await tapMakeup(tester, 'submit');
    expect(find.text('Reposição marcada'), findsOneWidget);
  });

  testWidgets('marcando: trava, e um segundo toque não marca de novo', (
    tester,
  ) async {
    final server = await pumpMakeup(tester);
    server.gate = Completer<void>();
    await tapMakeup(tester, 'submit');
    expect(find.text('Marcando Sáb 2 · 09:00'), findsOneWidget);
    await tester.tap(makeupKey('submit'), warnIfMissed: false);
    await tester.tap(makeupKey('class-c2'), warnIfMissed: false);
    await settleTicket(tester);
    expect(server.calls, hasLength(1));
    expect(find.text('Sábados'), findsOneWidget);
    server.gate!.complete();
    await settleTicket(tester);
    expect(find.text('Reposição marcada'), findsOneWidget);
  });

  testWidgets('dois créditos: abre no pedido e troca pela aba', (tester) async {
    final server = FakeMakeupServer(
      credits: const [makeupEarlierCredit, makeupCredit],
    );
    await pumpMakeup(tester, server: server, creditId: 'cr1');
    expect(makeupKey('option-c4-2027-01-23'), findsOneWidget);
    await tapMakeup(tester, 'credit-cr0');
    expect(makeupKey('option-c4-2027-01-23'), findsNothing);
    await tapMakeup(tester, 'submit');
    expect(server.calls, ['book cr0 c4-2027-01-02']);
    expect(
      find.textContaining('Você ainda tem 1 crédito, até 27 jan.'),
      findsOneWidget,
    );
  });

  testWidgets('sem turma até vencer', (tester) async {
    await pumpMakeup(tester, server: FakeMakeupServer(options: const []));
    expect(makeupKey('empty'), findsOneWidget);
    expect(find.text('Ver minhas aulas'), findsOneWidget);
  });

  testWidgets('sem internet não diz "sem crédito"; tentar de novo carrega', (
    tester,
  ) async {
    final server = FakeMakeupServer()
      ..creditsFailure = const ClassPresenceException('Sem conexão.')
      ..optionsFailure = const ClassPresenceException('Sem turmas agora.');
    await pumpMakeup(tester, server: server);
    expect(makeupKey('no-credit'), findsNothing);
    expect(find.text('Sem conexão.'), findsOneWidget);

    server.creditsFailure = null;
    await tapMakeup(tester, 'submit');
    expect(find.text('Sem turmas agora.'), findsOneWidget);

    server.optionsFailure = null;
    await tapMakeup(tester, 'submit');
    expect(find.text('Sábados'), findsOneWidget);
  });

  testWidgets('muitas turmas: rola, e abrir a última a traz para a tela', (
    tester,
  ) async {
    await pumpMakeup(
      tester,
      server: FakeMakeupServer(
        options: [
          for (var i = 0; i < 12; i++)
            makeupOption('t$i', '2027-01-${10 + i}', className: 'Turma $i'),
        ],
      ),
    );
    await tapMakeup(tester, 'class-t11');
    final date = tester.getRect(makeupKey('option-t11-2027-01-21'));
    expect(date.bottom, lessThan(tester.getRect(makeupKey('submit')).top));
  });

  for (final (size, scale) in [
    (const Size(320, 568), 1.0),
    (const Size(320, 568), 2.0),
    (const Size(390, 844), 1.3),
    (const Size(844, 390), 1.0),
    (const Size(820, 1180), 1.0),
  ]) {
    testWidgets('cabe em ${size.width}x${size.height}, fonte $scale', (
      tester,
    ) async {
      await pumpMakeup(tester, size: size, textScale: scale, still: false);
      expect(tester.takeException(), isNull);
      await tapMakeup(tester, 'class-c2');
      await tapMakeup(tester, 'option-c2-2026-12-29');
      await tapMakeup(tester, 'submit');
      expect(find.text('Você entrou na fila'), findsOneWidget);
      await tapMakeup(tester, 'submit');
      await tapMakeup(tester, 'submit');
      expect(find.text('Reposição marcada'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('o leitor de tela ouve a turma fechada numa frase', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpMakeup(tester);
    expect(
      find.bySemanticsLabel(
        'Vôlei Intermediário B, ter e qui às 19:00. Bruno, seu professor. '
        'Próxima com vaga: Qui 7, 1 vaga. Abrir turma',
      ),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('a seta não fecha a tela com a resposta a caminho', (
    tester,
  ) async {
    final server = await pumpMakeup(tester);
    server.gate = Completer<void>();
    await tapMakeup(tester, 'submit');
    await tester.tap(find.bySemanticsLabel('Voltar'), warnIfMissed: false);
    await settleTicket(tester);
    server.gate!.complete();
    await settleTicket(tester);
    expect(find.text('Reposição marcada'), findsOneWidget);
  });

  testWidgets('arrasto que termina durante o envio não troca a escolha', (
    tester,
  ) async {
    final server = await pumpMakeup(tester, still: false);
    server.gate = Completer<void>();
    final finger = await tester.startGesture(
      tester.getCenter(makeupKey('class-c2')),
    );
    for (var i = 0; i < 8; i++) {
      await finger.moveBy(const Offset(0, -25));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.tap(makeupKey('submit'));
    await tester.pump();
    await finger.up();
    await settleTicket(tester);
    expect(find.text('Marcando Sáb 2 · 09:00'), findsOneWidget);
    server.gate!.complete();
    await settleTicket(tester);
    expect(server.calls, ['book cr1 c4-2027-01-02']);
  });

  testWidgets('a aula sumiu: o toque seguinte não gasta o crédito em outra', (
    tester,
  ) async {
    final server = await pumpMakeup(tester);
    server
      ..failure = const ClassPresenceException('Esta aula já começou.')
      ..options = [makeupOption('c2', '2027-01-07')];
    await tapMakeup(tester, 'submit');
    expect(find.text('Escolher outra aula'), findsOneWidget);
    expect(find.text('Esta aula já começou.'), findsOneWidget);

    server.failure = null;
    await tapMakeup(tester, 'submit');
    expect(server.calls, hasLength(1));
    expect(find.text('Repor em Qui 7 · 19:00'), findsOneWidget);
    await tapMakeup(tester, 'submit');
    expect(server.calls.last, 'book cr1 c2-2027-01-07');
  });

  testWidgets('a aula sumiu e o resto está lotado: nada fica escolhido', (
    tester,
  ) async {
    final server = await pumpMakeup(tester);
    server
      ..failure = const ClassPresenceException('Esta aula já começou.')
      ..options = [makeupOption('c2', '2027-01-07', spots: 0)];
    await tapMakeup(tester, 'submit');
    expect(find.text('Qui 7 · 19:00 está lotada'), findsOneWidget);
    expect(makeupKey('queue-panel'), findsNothing);
  });

  testWidgets('resposta perdida com o crédito gasto: não oferece repor', (
    tester,
  ) async {
    final server = await pumpMakeup(tester);
    server
      ..failure = const ClassPresenceException('Sem conexão.')
      ..credits = const [];
    await tapMakeup(tester, 'submit');
    expect(makeupKey('gone'), findsOneWidget);
    await tapMakeup(tester, 'submit');
    expect(find.text('minhas aulas'), findsOneWidget);
  });

  testWidgets('crédito pedido que não existe: avisa antes de usar outro', (
    tester,
  ) async {
    await pumpMakeup(tester, creditId: 'crX');
    expect(find.text('Este crédito já foi usado ou venceu.'), findsOneWidget);
    await tapMakeup(tester, 'submit');
    expect(find.text('Repor em Sáb 2 · 09:00'), findsOneWidget);
  });

  testWidgets('turmas falharam: dá para trocar de crédito ou recarregar', (
    tester,
  ) async {
    final server =
        FakeMakeupServer(credits: const [makeupEarlierCredit, makeupCredit])
          ..optionsFailure = const ClassPresenceException(
            'Este crédito já foi usado.',
          );
    await pumpMakeup(tester, server: server);
    expect(makeupKey('failed'), findsOneWidget);
    expect(makeupKey('credit-cr1'), findsOneWidget);

    server
      ..credits = const [makeupCredit]
      ..optionsFailure = null;
    await tapMakeup(tester, 'submit');
    expect(find.text('vale até 27 jan'), findsOneWidget);
    expect(find.text('Repor em Sáb 2 · 09:00'), findsOneWidget);
  });

  testWidgets('"Ver minhas aulas" passa pelo detalhe da aula aberto no meio', (
    tester,
  ) async {
    await pumpMakeup(tester, isOverDetail: true);
    await tapMakeup(tester, 'submit');
    await tapMakeup(tester, 'submit');
    expect(find.text('minhas aulas'), findsOneWidget);
    expect(find.text('bilhete da aula'), findsNothing);
  });

  for (final (size, scale) in [
    (const Size(844, 390), 2.0),
    (const Size(320, 568), 3.0),
    (const Size(360, 640), 3.0),
  ]) {
    testWidgets('erro longo em ${size.width}x${size.height}, fonte $scale', (
      tester,
    ) async {
      final server = await pumpMakeup(tester, size: size, textScale: scale);
      server.failure = ClassPresenceException('A arena recusou. ' * 6);
      await tapMakeup(tester, 'submit');
      expect(tester.takeException(), isNull);
      expect(makeupKey('error'), findsOneWidget);
      expect(
        tester.getRect(makeupKey('submit')).bottom,
        lessThanOrEqualTo(size.height),
      );
      server.failure = null;
      await tapMakeup(tester, 'submit');
      expect(find.text('Reposição marcada'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('próxima aula fora da hora da turma mostra a hora dela', (
    tester,
  ) async {
    await pumpMakeup(
      tester,
      server: FakeMakeupServer(
        options: [
          makeupOption('c4', '2027-01-02'),
          makeupOption('c5', '2027-01-05', start: '07:00'),
          makeupOption('c5', '2027-01-11'),
          makeupOption('c5', '2027-01-18'),
        ],
      ),
    );
    expect(find.text('Ter 5, 07:00'), findsOneWidget);
  });
}
