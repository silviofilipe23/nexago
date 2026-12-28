import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/class_directory/domain/class_directory.dart';
import 'package:nexago_app/features/class_directory/domain/class_trial.dart';
import 'package:nexago_app/features/class_directory/infrastructure/class_directory_repository.dart';

import 'class_provider_palco_test_support.dart';
import 'class_trial_test_support.dart';

void main() {
  setUpAll(loadClassDirectoryFonts);

  group('cabe em qualquer tela', () {
    const small = Size(320, 568);
    const smallSafe = EdgeInsets.only(top: 20);
    final long = trialOpen([
      trialOption(
        'l1',
        'l',
        trialToday,
        '19:00',
        end: '20:30',
        name: 'Turma intermediária avançada de recepção e levantamento',
        level: 'Intermediário para avançado',
        teacher: 'Maria Aparecida do Nascimento Albuquerque',
        place: 'Quadra central coberta',
        spots: 12,
      ),
      trialOption('l2', 'l', trialToday, '21:00'),
      trialOption('l3', 'l', '2026-12-29', '', name: 'Aberta'),
    ]);

    for (final (name, size, safe, scale) in [
      ('320×568', small, smallSafe, 1.0),
      ('fonte 1.3', const Size(390, 844), null, 1.3),
      ('fonte 2.0', const Size(390, 844), null, 2.0),
      ('320×568 com fonte 2.0', small, smallSafe, 2.0),
      ('deitado', const Size(844, 390), EdgeInsets.zero, 1.0),
      ('deitado com fonte 2.0', const Size(844, 390), EdgeInsets.zero, 2.0),
      ('tablet', const Size(1024, 1366), null, 1.0),
    ]) {
      Future<FakeTrialRepository> at(
        WidgetTester tester, {
        ClassProviderDetail? detail,
        ClassTrialOptions? data,
        FakeTrialRepository? repo,
        String? classId,
      }) =>
          pumpTrial(
            tester,
            detail: detail,
            data: data,
            repo: repo,
            classId: classId,
            size: size,
            safeArea: safe ?? const EdgeInsets.only(top: 59, bottom: 34),
            textScale: scale,
          );

      testWidgets('$name: escolher, errar e agendar', (tester) async {
        final repo = await at(tester, classId: 't4');
        expect(tester.takeException(), isNull);
        repo.bookError = const ClassDirectoryException('A aula está sem vaga.');
        await tap(tester, trialSubmitKey);
        expect(find.text('Escolha outra aula'), findsOneWidget);
        // Deitado com fonte grande o cartão é mais alto que o vão da folha.
        await Scrollable.ensureVisible(
          tester.element(find.byKey(trialOptionKey('1231-t1'))),
          alignment: 0.5,
        );
        await settlePalco(tester);
        await tap(tester, trialOptionKey('1231-t1'));
        repo.bookError = null;
        await tap(tester, trialSubmitKey);
        expect(find.byKey(trialBookedKey), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('$name: nomes compridos', (tester) async {
        await at(tester, data: long);
        expect(tester.takeException(), isNull);
        // A aula sem horário.
        final next = find.byKey(trialDayKey('2026-12-29'));
        await tester.ensureVisible(next);
        await settlePalco(tester);
        await tester.tap(next);
        await settlePalco(tester);
        expect(find.byKey(trialOptionKey('l3')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('$name: sem internet ao agendar', (tester) async {
        final repo = await at(tester, classId: 't4');
        repo
          ..bookError = const ClassDirectoryException(
            'Não foi possível agendar a experimental. Tente novamente.',
            code: 'unavailable',
          )
          ..loadError = const ClassDirectoryException('Sem conexão.');
        await tap(tester, trialSubmitKey);
        expect(tester.takeException(), isNull);
        final again = find.byKey(const Key('class-trial-failure-retry'));
        await tester.ensureVisible(again);
        await settlePalco(tester);
        repo.loadError = null;
        await tester.tap(again);
        await settlePalco(tester);
        expect(again, findsNothing);
      });

      testWidgets('$name: CT confirmado', (tester) async {
        await at(
          tester,
          detail: palcoLongTrial,
          data: trialBooked(long.options.first, bookingId: 'b'),
        );
        await tester
            .ensureVisible(find.byKey(const Key('class-trial-calendar')));
        await settlePalco(tester);
        expect(tester.takeException(), isNull);
      });

      testWidgets('$name: marcada com nomes compridos', (tester) async {
        await at(
          tester,
          detail: palcoLongTrial,
          data: trialBooked(long.options.first,
              status: 'pending', bookingId: 'b'),
        );
        await tester.ensureVisible(find.byKey(trialCancelKey));
        await settlePalco(tester);
        await tap(tester, trialCancelKey);
        expect(tester.takeException(), isNull);
      });

      testWidgets('$name: vazio', (tester) async {
        await at(tester, data: trialOpen(const []));
        expect(tester.takeException(), isNull);
      });

      testWidgets('$name: falha', (tester) async {
        await at(
          tester,
          repo: FakeTrialRepository(trialOpen(const []))
            ..loadError = const ClassDirectoryException('Sem conexão.'),
        );
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('no tablet a folha é uma coluna no meio', (tester) async {
      await pumpTrial(tester, classId: 't2', size: const Size(1024, 1366));
      final box = tester.getRect(find.byKey(trialSurfaceKey));
      expect(box.width, 560);
      expect(box.center.dx, 512);
      expect(box.bottom, 1366);
    });

    testWidgets('no claro também abre inteira', (tester) async {
      await pumpTrial(tester, classId: 't2', brightness: Brightness.light);
      expect(find.text('Seg 28 · 19:00'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
