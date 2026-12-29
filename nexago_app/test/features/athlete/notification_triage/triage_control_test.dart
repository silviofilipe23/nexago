import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/notification_triage/notification_triage.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/notification_triage/triage_control.dart';

import 'notification_triage_test_support.dart';
import 'triage_news_test_support.dart';

Future<List<String>> _pump(
  WidgetTester tester,
  NotificationTriage triage, {
  bool showBackToTop = false,
  Size size = phoneSize,
  double textScale = 1,
}) async {
  final calls = <String>[];
  await pumpTriageWidget(
    tester,
    Align(
      alignment: Alignment.bottomCenter,
      child: TriageFloatingControl(
        triage: triage,
        showBackToTop: showBackToTop,
        onToggleUnread: () => calls.add('filter'),
        onReadAll: () => calls.add('readAll'),
        onClearNews: () => calls.add('clear'),
        onBackToTop: () => calls.add('top'),
      ),
    ),
    size: size,
    textScale: textScale,
  );
  return calls;
}

final _withDeck = [
  partnerInvite('convite'),
  paymentReminder('conta'),
  triageNotification('nova'),
];

void main() {
  setUpAll(loadTriageFonts);

  testWidgets('normal: filtra com a contagem e lê tudo', (tester) async {
    final calls = await _pump(tester, triageOf(_withDeck));

    expect(find.text('3'), findsOne);
    expect(find.byIcon(Icons.check_rounded), findsNothing);
    await tester.tap(find.text('Só não lidas'));
    await tester.tap(find.text('Ler tudo'));

    expect(calls, ['filter', 'readAll']);
  });

  testWidgets('filtro ligado ganha a marca, não só a cor', (tester) async {
    final handle = tester.ensureSemantics();
    final calls = await _pump(tester, triageOf(_withDeck, unreadOnly: true));

    expect(find.byIcon(Icons.check_rounded), findsOne);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Só não lidas, 3')),
      isSemantics(isButton: true, hasToggledState: true, isToggled: true),
    );
    await tester.tap(find.text('Só não lidas'));

    expect(calls, ['filter']);
    handle.dispose();
  });

  testWidgets('"Ler tudo" trava quando só resta o que espera resposta', (
    tester,
  ) async {
    final calls = await _pump(tester, triageOf([partnerInvite('convite')]));

    await tester.tap(find.text('Ler tudo'), warnIfMissed: false);

    expect(calls, isEmpty);
  });

  testWidgets('filtro ligado sem não lidas ainda dá para desligar', (
    tester,
  ) async {
    final calls = await _pump(
      tester,
      triageOf([triageNotification('a', read: true)], unreadOnly: true),
    );

    await tester.tap(find.text('Só não lidas'));

    expect(calls, ['filter']);
  });

  testWidgets('tudo lido e baralho vazio vira "Limpar novidades"', (
    tester,
  ) async {
    final calls = await _pump(
      tester,
      triageOf([triageNotification('a', read: true)]),
    );

    expect(find.text('Ler tudo'), findsNothing);
    final label = tester.widget<Text>(find.text('Limpar novidades'));
    expect(label.style?.fontWeight, FontWeight.w500);
    await tester.tap(find.text('Limpar novidades'));

    expect(calls, ['clear']);
  });

  testWidgets('sem notificação nenhuma não aparece', (tester) async {
    await _pump(tester, triageOf(const []));

    expect(find.byType(Text), findsNothing);
  });

  testWidgets('longe do baralho, volta ao topo com o total dele', (
    tester,
  ) async {
    final calls = await _pump(tester, triageOf(_withDeck), showBackToTop: true);

    expect(find.text('2'), findsOne);
    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));

    expect(calls, ['top']);
  });

  testWidgets('com o baralho vazio não oferece voltar', (tester) async {
    await _pump(
      tester,
      triageOf([triageNotification('a')]),
      showBackToTop: true,
    );

    expect(find.byIcon(Icons.arrow_upward_rounded), findsNothing);
  });

  testWidgets('os alvos têm pelo menos 44 e a altura é a prometida', (
    tester,
  ) async {
    await _pump(tester, triageOf(_withDeck), showBackToTop: true);

    for (final id in ['top', 'unread', 'read-all']) {
      final size = tester.getSize(find.byKey(Key('triage-control-$id')));
      expect(size.height, greaterThanOrEqualTo(44), reason: id);
      expect(size.width, greaterThanOrEqualTo(44), reason: id);
    }
    expect(
      tester.getSize(find.byType(TriageFloatingControl)).height,
      lessThan(kTriageControlReservedHeight),
    );
  });

  for (final scale in [1.0, 1.3]) {
    testWidgets('cabe em 320 com fonte $scale e tudo ligado', (tester) async {
      await _pump(
        tester,
        triageOf([
          ..._withDeck,
          for (var i = 0; i < 40; i++) triageNotification('n$i'),
        ], unreadOnly: true),
        showBackToTop: true,
        size: smallPhoneSize,
        textScale: scale,
      );

      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(TriageFloatingControl)).width,
        lessThanOrEqualTo(320),
      );
    });
  }
}
