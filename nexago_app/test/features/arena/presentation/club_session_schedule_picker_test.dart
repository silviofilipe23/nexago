import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/arena/presentation/club_session_schedule_picker.dart';

void main() {
  group('helpers de data/horário', () {
    test('clubParseTime / clubFormatTime / clubDateKey', () {
      expect(clubParseTime('08:30'), const TimeOfDay(hour: 8, minute: 30));
      expect(clubParseTime('8h'), isNull);
      expect(clubFormatTime(const TimeOfDay(hour: 7, minute: 5)), '07:05');
      expect(clubDateKey(DateTime(2030, 7, 6)), '2030-07-06');
    });
  });

  group('showClubSessionCapacityDialog', () {
    Future<int?> open(WidgetTester tester,
        {int initial = 24, int minimum = 1}) async {
      int? result;
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await showClubSessionCapacityDialog(
                context,
                initial: initial,
                minimum: minimum,
              );
            },
            child: const Text('abrir'),
          ),
        ),
      ));
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      return result;
    }

    FilledButton confirm(WidgetTester tester) => tester
        .widget<FilledButton>(find.widgetWithText(FilledButton, 'Confirmar'));

    testWidgets('vem preenchido e devolve o valor digitado', (tester) async {
      int? result;
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result =
                  await showClubSessionCapacityDialog(context, initial: 24);
            },
            child: const Text('abrir'),
          ),
        ),
      ));
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      expect(find.text('24'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '30');
      await tester.pump();
      await tester.tap(find.text('Confirmar'));
      await tester.pumpAndSettle();
      expect(result, 30);
    });

    testWidgets('não aceita abaixo de quem já está na lista', (tester) async {
      await open(tester, initial: 10, minimum: 7);
      await tester.enterText(find.byType(TextField), '6');
      await tester.pump();
      expect(confirm(tester).onPressed, isNull);
      expect(find.textContaining('mínimo 7'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '7');
      await tester.pump();
      expect(confirm(tester).onPressed, isNotNull);
    });

    testWidgets('não aceita acima de 500 nem zero', (tester) async {
      await open(tester);
      await tester.enterText(find.byType(TextField), '501');
      await tester.pump();
      expect(confirm(tester).onPressed, isNull);
      await tester.enterText(find.byType(TextField), '0');
      await tester.pump();
      expect(confirm(tester).onPressed, isNull);
    });
  });
}
