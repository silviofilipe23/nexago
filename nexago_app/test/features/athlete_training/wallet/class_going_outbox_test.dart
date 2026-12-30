import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete_training/application/class_going_outbox.dart';
import 'package:nexago_app/features/athlete_training/domain/class_presence.dart';
import 'package:nexago_app/features/athlete_training/infrastructure/class_presence_repository.dart';

void main() {
  late List<String> sent;
  late List<(String, int, int)> failures;
  late Set<String> failing;
  late Completer<void> refreshed;

  setUp(() {
    sent = [];
    failures = [];
    failing = {};
  });

  ClassGoingOutbox build() {
    // Aqui, e não no setUp: o futuro precisa nascer dentro do relógio falso.
    refreshed = Completer();
    return ClassGoingOutbox(
      send: (id) async {
        sent.add(id);
        if (failing.contains(id)) throw const ClassPresenceException('Já era.');
        return const ClassRsvpResult(credit: null, creditId: null);
      },
      refresh: () => refreshed.future,
      onFailure: (message, failed, total) =>
          failures.add((message, failed, total)),
    );
  }

  testWidgets('segura 5 s, manda e só esquece quando a agenda chega', (
    tester,
  ) async {
    final box = build()..add(['a']);
    await tester.pump(const Duration(milliseconds: 4900));
    expect(sent, isEmpty);
    expect(box.canUndo, isTrue);
    await tester.pump(const Duration(milliseconds: 200));
    expect(sent, ['a']);
    expect(box.canUndo, isFalse);
    expect(box.going, {'a'});
    refreshed.complete();
    await tester.pump();
    expect(box.going, isEmpty);
  });

  testWidgets('desfazer não manda nada', (tester) async {
    final box = build()
      ..add(['a'])
      ..undo();
    await tester.pump(const Duration(seconds: 10));
    expect(sent, isEmpty);
    expect(box.going, isEmpty);
  });

  testWidgets('responder outra aula manda a anterior na hora', (tester) async {
    final box = build()
      ..add(['a'])
      ..add(['b']);
    await tester.pump();
    expect(sent, ['a']);
    expect(box.going, {'a', 'b'});
    box.close();
    await tester.pump();
    expect(sent, ['a', 'b']);
  });

  testWidgets('fechar a tela manda a resposta e ainda avisa da falha', (
    tester,
  ) async {
    failing = {'a'};
    build()
      ..add(['a'])
      ..close();
    await tester.pump();
    expect(sent, ['a']);
    expect(failures, [('Já era.', 1, 1)]);
    refreshed.complete();
    await tester.pump();
  });

  testWidgets('de várias, volta atrás só a que falhou', (tester) async {
    failing = {'b'};
    final box = build()
      ..add(['a', 'b', 'c'])
      ..flush();
    await tester.pump();
    expect(box.going, {'a', 'c'});
    expect(failures, [('Já era.', 1, 3)]);
  });

  testWidgets('sem conseguir reler a agenda, o "Vou" enviado fica', (
    tester,
  ) async {
    final box = build()
      ..add(['a'])
      ..flush();
    await tester.pump();
    refreshed.completeError(Exception('sem rede'));
    await tester.pump();
    expect(box.going, {'a'});
    box.forget('a');
    expect(box.going, isEmpty);
  });

  testWidgets('um envio lento não segura o seguinte', (tester) async {
    final slow = Completer<void>();
    final box = ClassGoingOutbox(
      send: (id) async {
        sent.add(id);
        if (id == 'a') await slow.future;
        return const ClassRsvpResult(credit: null, creditId: null);
      },
      refresh: () async {},
      onFailure: (_, _, _) {},
    );
    var isDone = false;
    box.add(['a']);
    unawaited(box.flush());
    box.add(['b']);
    unawaited(box.flush().then((_) => isDone = true));
    await tester.pump();
    expect(sent, ['a', 'b']);
    expect(box.going, {'a'});
    expect(isDone, isFalse);
    slow.complete();
    await tester.pump();
    expect(isDone, isTrue);
    expect(box.going, isEmpty);
  });
}
