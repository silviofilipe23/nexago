import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/notification_triage/notification_triage_session.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/notification_triage/triage_undo_bar.dart';

import 'triage_news_test_support.dart';

const _single = TriageUndo(ids: {'a'}, kind: TriageDismissalKind.single);
const _other = TriageUndo(ids: {'b'}, kind: TriageDismissalKind.single);

Future<ValueNotifier<TriageUndo?>> _pump(
  WidgetTester tester, {
  required TriageUndo? undo,
  VoidCallback? onUndo,
  Size size = phoneSize,
  double textScale = 1,
}) async {
  final notifier = ValueNotifier(undo);
  addTearDown(notifier.dispose);
  await pumpTriageWidget(
    tester,
    Align(
      alignment: Alignment.bottomCenter,
      child: ValueListenableBuilder(
        valueListenable: notifier,
        builder: (_, value, _) =>
            TriageUndoBar(undo: value, onUndo: onUndo ?? () {}),
      ),
    ),
    size: size,
    textScale: textScale,
  );
  return notifier;
}

void main() {
  setUpAll(loadTriageFonts);

  testWidgets('sem dispensa não ocupa lugar', (tester) async {
    await _pump(tester, undo: null);

    expect(find.text('Desfazer'), findsNothing);
    expect(tester.getSize(find.byType(TriageUndoBar)).height, 0);
  });

  testWidgets('mostra o que saiu e desfaz', (tester) async {
    var undone = 0;
    await _pump(tester, undo: _single, onUndo: () => undone++);

    expect(find.text('Dispensada'), findsOne);
    await tester.tap(find.text('Desfazer'));

    expect(undone, 1);
    expect(
      tester.getSize(find.byKey(const Key('triage-undo-button'))).height,
      greaterThanOrEqualTo(44),
    );
  });

  testWidgets('sai com animação e, saindo, não responde ao toque', (
    tester,
  ) async {
    var undone = 0;
    final undo = await _pump(tester, undo: _single, onUndo: () => undone++);

    undo.value = null;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));

    expect(find.text('Desfazer'), findsOne);
    await tester.tap(find.text('Desfazer'), warnIfMissed: false);
    expect(undone, 0);

    await tester.pumpAndSettle();
    expect(find.text('Desfazer'), findsNothing);
  });

  testWidgets('anuncia cada dispensa uma vez', (tester) async {
    final spoken = <String>[];
    tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<Object?>(
      SystemChannels.accessibility,
      (message) async {
        final data = (message! as Map)['data'] as Map;
        if (data['message'] case final String text) spoken.add(text);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
            SystemChannels.accessibility,
            null,
          ),
    );

    final undo = await _pump(tester, undo: _single);
    undo.value = _other;
    await tester.pumpAndSettle();

    expect(spoken, hasLength(2));
    expect(spoken.first, startsWith('Dispensada'));
    expect(find.text('Desfazer'), findsOne);
  });

  testWidgets('cabe em 320 com fonte 1.3', (tester) async {
    await _pump(
      tester,
      undo: const TriageUndo(ids: {'a'}, kind: TriageDismissalKind.news),
      size: smallPhoneSize,
      textScale: 1.3,
    );

    expect(tester.takeException(), isNull);
  });
}
