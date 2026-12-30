import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete_training/infrastructure/class_presence_repository.dart';

import '../../athlete/class_ticket/class_ticket_test_support.dart';
import 'makeup_fixtures.dart';
import 'makeup_test_support.dart';

typedef _Steps = Future<void> Function(WidgetTester, FakeMakeupServer);

/// Só gera imagem, para comparar com o desenho a olho:
///
/// `MAKEUP_SHOTS=/caminho flutter test <este arquivo>`
void main() {
  setUpAll(setUpClassTicketTests);

  void shot(
    String name, {
    FakeMakeupServer Function()? server,
    Size size = ticketPhone,
    EdgeInsets safeArea = ticketPhoneSafe,
    Brightness brightness = Brightness.dark,
    double textScale = 1,
    _Steps? steps,
  }) => testWidgets(name, skip: makeupShotsDir == null, (tester) async {
    // O teste desenha sombra como mancha dura; aqui interessa a de verdade.
    debugDisableShadows = false;
    final backend = await pumpMakeup(
      tester,
      server: server?.call(),
      size: size,
      safeArea: safeArea,
      brightness: brightness,
      textScale: textScale,
    );
    await steps?.call(tester, backend);
    await saveMakeupShot(tester, name);
    debugDisableShadows = true;
    expect(tester.takeException(), isNull);
    final gate = backend.gate;
    if (gate != null) {
      gate.complete();
      await settleTicket(tester);
    }
  });

  Future<void> submit(WidgetTester tester, FakeMakeupServer _) =>
      tapMakeup(tester, 'submit');
  Future<void> openFull(WidgetTester tester, FakeMakeupServer _) async {
    await tapMakeup(tester, 'class-c2');
    await tapMakeup(tester, 'option-c2-2026-12-29');
  }

  Future<void> joinQueue(WidgetTester tester, FakeMakeupServer server) async {
    await openFull(tester, server);
    await submit(tester, server);
  }

  Future<void> busy(WidgetTester tester, FakeMakeupServer server) async {
    server.gate = Completer<void>();
    await submit(tester, server);
  }

  Future<void> fail(WidgetTester tester, FakeMakeupServer server) async {
    server.failure = const ClassPresenceException('A aula está sem vaga.');
    await submit(tester, server);
  }

  FakeMakeupServer two() =>
      FakeMakeupServer(credits: const [makeupEarlierCredit, makeupCredit]);
  FakeMakeupServer noCredit() => FakeMakeupServer(credits: const []);
  FakeMakeupServer empty() => FakeMakeupServer(options: const []);
  FakeMakeupServer one() =>
      FakeMakeupServer(options: [makeupLesson('c4-2027-01-02')]);
  FakeMakeupServer many() => FakeMakeupServer(
    options: [
      ...makeupOptions,
      for (final (id, hour) in [
        ('c6', '06:00'),
        ('c7', '12:00'),
        ('c8', '18:00'),
      ])
        for (final day in ['2027-01-04', '2027-01-06', '2027-01-08'])
          makeupOption(
            id,
            day,
            start: hour,
            same: false,
            className: 'Vôlei de praia intermediário feminino da manhã',
            teacher: 'Maximiliano Albuquerque de Vasconcelos',
          ),
    ],
  );
  FakeMakeupServer allFull() => FakeMakeupServer(
    options: [
      makeupOption('c4', '2027-01-02', spots: 0),
      makeupOption('c2', '2026-12-29', spots: 0),
    ],
  );

  const small = Size(320, 568);
  const smallSafe = EdgeInsets.only(top: 20);
  const light = Brightness.light;

  shot('01-abrir');
  shot('02-lotada', steps: openFull);
  shot('03-marcada', steps: submit);
  shot('04-dois', server: two);
  shot('05-erro', steps: fail);
  shot('06-vazio', server: empty);
  shot('07-sem-credito', server: noCredit);
  shot('08-fila', steps: joinQueue);
  shot('09-ocupado', steps: busy);
  shot('10-uma-turma', server: one);
  shot('11-muitas', server: many);
  shot(
    '12-muitas-aberta',
    server: many,
    steps: (tester, _) => tapMakeup(tester, 'class-c8'),
  );
  shot('13-tudo-lotado', server: allFull);
  shot(
    '14-falha',
    server: () => FakeMakeupServer()
      ..creditsFailure = const ClassPresenceException(
        'Não foi possível carregar seus créditos.',
      ),
  );
  shot('20-claro-abrir', brightness: light);
  shot('21-claro-lotada', brightness: light, steps: openFull);
  shot('22-claro-marcada', brightness: light, steps: submit);
  shot('23-claro-dois', brightness: light, server: two);
  shot('24-claro-sem-credito', brightness: light, server: noCredit);
  shot('25-claro-vazio', brightness: light, server: empty);
  shot('26-claro-erro', brightness: light, steps: fail);
  shot('30-pequena-abrir', size: small, safeArea: smallSafe);
  shot('31-pequena-lotada', size: small, safeArea: smallSafe, steps: openFull);
  shot('32-pequena-marcada', size: small, safeArea: smallSafe, steps: submit);
  shot(
    '33-pequena-sem-credito',
    size: small,
    safeArea: smallSafe,
    server: noCredit,
  );
  shot('40-fonte-1.3', textScale: 1.3);
  shot('41-fonte-2', textScale: 2);
  shot('42-fonte-2-lotada', textScale: 2, steps: openFull);
  shot('43-fonte-2-marcada', textScale: 2, steps: submit);
  shot('50-tablet', size: const Size(820, 1180));

  shot(
    '51-credito-sumiu',
    steps: (tester, server) async {
      server
        ..failure = const ClassPresenceException('Sem conexão.')
        ..credits = const [];
      await submit(tester, server);
    },
  );
  shot(
    '52-aula-sumiu',
    steps: (tester, server) async {
      server
        ..failure = const ClassPresenceException('Esta aula já começou.')
        ..options = [
          for (final o in makeupOptions)
            if (o.sessionId != 'c4-2027-01-02') o,
        ];
      await submit(tester, server);
    },
  );
  shot(
    '53-turmas-falharam',
    server: () =>
        FakeMakeupServer(credits: const [makeupEarlierCredit, makeupCredit])
          ..optionsFailure = const ClassPresenceException(
            'Este crédito já foi usado.',
          ),
  );
}
