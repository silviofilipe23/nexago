import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/agenda/class_agenda_entry.dart';
import 'package:nexago_app/features/athlete_training/domain/class_presence.dart';
import 'package:nexago_app/features/athlete_training/infrastructure/class_presence_repository.dart';

import '../../athlete/class_ticket/class_ticket_fixtures.dart';
import '../../athlete/class_ticket/class_ticket_test_support.dart';
import 'not_going_test_support.dart';

typedef _Steps = Future<void> Function(WidgetTester, FakeNotGoingServer);

final _longMessage =
    ('Machuquei o tornozelo ontem e o médico pediu repouso. ' * 6).substring(
      0,
      280,
    );

/// Só gera imagem, para comparar com o desenho a olho:
///
/// `NOT_GOING_SHOTS=/caminho flutter test <este arquivo>`
void main() {
  setUpAll(setUpClassTicketTests);

  void shot(
    String name, {
    ClassAgendaEntry? entry,
    DateTime? now,
    ClassRsvpResult outcome = grantedOutcome,
    String athlete = 'Bia Martins',
    Size size = ticketPhone,
    EdgeInsets safeArea = ticketPhoneSafe,
    Brightness brightness = Brightness.dark,
    double textScale = 1,
    _Steps? steps,
  }) {
    testWidgets(name, skip: notGoingShotsDir == null, (tester) async {
      // O teste desenha sombra como mancha dura; aqui interessa a de verdade.
      debugDisableShadows = false;
      final server = await openNotGoingSheet(
        tester,
        entry: entry,
        now: now,
        outcome: outcome,
        athlete: athlete,
        size: size,
        safeArea: safeArea,
        brightness: brightness,
        textScale: textScale,
      );
      await steps?.call(tester, server);
      await _save(tester, name);
      debugDisableShadows = true;
      expect(tester.takeException(), isNull);
      final gate = server.gate;
      if (gate != null) {
        gate.complete();
        await settleTicket(tester);
      }
    });
  }

  Future<void> notify(WidgetTester tester, FakeNotGoingServer _) =>
      tapNotGoing(tester, 'notify');
  Future<void> writeLong(WidgetTester tester, FakeNotGoingServer _) async {
    await tester.enterText(notGoingKey('message'), _longMessage);
    await settleTicket(tester);
  }

  _Steps writeWithKeyboard(double keyboard) => (tester, server) async {
    await raiseKeyboard(tester, keyboard);
    await writeLong(tester, server);
  };
  _Steps busy(String id) => (tester, server) async {
    server.gate = Completer<void>();
    await tapNotGoing(tester, id);
    // Um quadro em que o giro aparece aberto.
    await tester.pump(const Duration(milliseconds: 420));
  };
  Future<void> fail(WidgetTester tester, FakeNotGoingServer server) async {
    server.failure = const ClassPresenceException(
      'Não foi possível enviar o aviso. Tente de novo.',
    );
    await tapNotGoing(tester, 'notify');
  }

  final makeup = ticketEntry(kind: 'makeup');
  final trial = ticketEntry(kind: 'trial');
  const late = ClassRsvpResult(credit: 'late');
  const none = ClassRsvpResult(credit: null);
  const small = Size(320, 568);
  const smallSafe = EdgeInsets.only(top: 20);

  shot('01-credito');
  shot('02-em-cima-da-hora', now: ticketCheckIn);
  shot('03-reposicao', entry: makeup);
  shot('04-experimental', entry: trial);
  shot('05-erro', steps: fail);
  shot('06-mensagem-280', steps: writeLong);
  shot('07-ocupado', steps: busy('notify'));
  shot('08-ocupado-repor', steps: busy('makeup'));
  shot('09-teclado', steps: writeWithKeyboard(336));
  shot(
    '10-motivo-saude-com-mensagem',
    steps: (tester, _) async {
      await tapNotGoing(tester, 'reason-health');
      await tester.enterText(notGoingKey('message'), 'Torci o pé ontem.');
      await settleTicket(tester);
    },
  );
  shot('11-prazo-em-outro-dia', now: ticketTwoDaysBefore);
  shot(
    '12-sem-nomes',
    entry: ticketEntry(teacherName: '', arenaName: ''),
    athlete: '',
  );
  shot(
    '13-nomes-compridos',
    entry: ticketEntry(
      kind: 'makeup',
      teacherName: 'Maximiliano Albuquerque de Vasconcelos',
      className: 'Vôlei de praia intermediário feminino da manhã',
      arenaName: 'Complexo Esportivo Beira-Mar',
    ),
    athlete: 'Maximiliano Souza',
  );

  shot('20-resultado-granted', steps: notify);
  shot('21-resultado-late', now: ticketCheckIn, outcome: late, steps: notify);
  shot(
    '22-resultado-limit',
    outcome: const ClassRsvpResult(credit: 'limit'),
    steps: notify,
  );
  shot(
    '23-resultado-returned',
    entry: makeup,
    outcome: const ClassRsvpResult(credit: 'returned'),
    steps: notify,
  );
  shot(
    '24-resultado-disabled',
    outcome: const ClassRsvpResult(credit: 'disabled'),
    steps: notify,
  );
  shot('25-resultado-experimental', entry: trial, outcome: none, steps: notify);
  shot('27-experimental-ocupado', entry: trial, steps: busy('notify'));
  shot(
    '26-resultado-com-mensagem',
    steps: (tester, server) async {
      await writeLong(tester, server);
      await notify(tester, server);
    },
  );

  for (final (name, now, outcome, steps)
      in <(String, DateTime, ClassRsvpResult, _Steps?)>[
        ('30-claro-credito', ticketBefore, grantedOutcome, null),
        ('31-claro-em-cima-da-hora', ticketCheckIn, late, null),
        ('32-claro-resultado', ticketBefore, grantedOutcome, notify),
        ('33-claro-erro', ticketBefore, grantedOutcome, fail),
        (
          '34-claro-limit',
          ticketBefore,
          const ClassRsvpResult(credit: 'limit'),
          notify,
        ),
      ]) {
    shot(
      name,
      now: now,
      outcome: outcome,
      brightness: Brightness.light,
      steps: steps,
    );
  }

  shot('35-claro-reposicao', entry: makeup, brightness: Brightness.light);
  shot('40-pequena-credito', size: small, safeArea: smallSafe);
  shot('41-pequena-resultado', size: small, safeArea: smallSafe, steps: notify);
  shot(
    '42-pequena-teclado',
    size: small,
    safeArea: smallSafe,
    steps: writeWithKeyboard(253),
  );
  shot('50-fonte-1.3-credito', textScale: 1.3);
  shot('51-fonte-1.3-resultado', textScale: 1.3, steps: notify);
  shot(
    '52-fonte-1.3-pequena',
    textScale: 1.3,
    size: small,
    safeArea: smallSafe,
  );
  shot('53-fonte-2-credito', textScale: 2);
}

/// Grava a tela inteira em `<NOT_GOING_SHOTS>/<name>.png`.
Future<void> _save(WidgetTester tester, String name) async {
  final folder = notGoingShotsDir;
  if (folder == null) return;
  // Sem isto as fotos saem em branco: no teste elas não decodificam sós.
  await tester.runAsync(() async {
    for (final element in find.byType(Image).evaluate()) {
      await precacheImage((element.widget as Image).image, element);
    }
  });
  await settleTicket(tester);
  final layer = tester.binding.rootElement?.renderObject?.debugLayer;
  final view = tester.binding.renderViews.first;
  await tester.runAsync(() async {
    final image = await (layer as OffsetLayer).toImage(
      Offset.zero & view.size,
      pixelRatio: 2,
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory(folder).create(recursive: true);
    if (bytes != null) {
      await File('$folder/$name.png').writeAsBytes(bytes.buffer.asUint8List());
    }
    image.dispose();
  });
}
