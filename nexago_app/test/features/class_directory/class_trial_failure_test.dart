import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/class_directory/domain/class_trial.dart';
import 'package:nexago_app/features/class_directory/infrastructure/class_directory_repository.dart';
import 'package:nexago_app/features/class_directory/presentation/widgets/trial_sheet/trial_error_band.dart';

import 'class_provider_palco_test_support.dart';
import 'class_trial_test_support.dart';

void main() {
  setUpAll(loadClassDirectoryFonts);

  group('erro ao agendar', () {
    const full = ClassDirectoryException('A aula está sem vaga.');

    Future<FakeTrialRepository> fail(
      WidgetTester tester, {
      required String classId,
      Object error = full,
      List<ClassTrialOption>? left,
      List<ClassTrialOption>? options,
    }) async {
      final repo = await pumpTrial(
        tester,
        classId: classId,
        data: trialOpen(options ?? trialCfcOptions),
      );
      repo
        ..bookError = error
        ..data = trialOpen(
          left ??
              [
                for (final o in options ?? trialCfcOptions)
                  if (o.sessionId != '1231-t4') o,
              ],
        );
      await tap(tester, trialSubmitKey);
      return repo;
    }

    testWidgets('nada escolhido até tocar na sugestão', (tester) async {
      final repo = await fail(tester, classId: 't4');
      expect(repo.booked, isEmpty);
      expect(repo.loads, 2);
      expect(find.text('A aula está sem vaga.'), findsOneWidget);
      expect(find.text('Qui 31 · 20:00 · Vôlei Avançado'), findsOneWidget);
      expect(find.byKey(trialOptionKey('1231-t4')), findsNothing);
      expect(find.text('OUTRA AULA DO DIA · INICIANTE'), findsOneWidget);
      expect(find.text('Escolha outra aula'), findsOneWidget);
      expect(find.text('Nada foi agendado'), findsOneWidget);
      expectEnabled(tester, 'Agendar. Escolha outra aula antes', on: false);

      await tap(tester, trialOptionKey('1231-t1'));
      expect(find.text('A aula está sem vaga.'), findsNothing);
      expect(find.text('Qui 31 · 18:00'), findsOneWidget);
      expectEnabled(tester, 'Agendar Qui 31 · 18:00');
      repo.bookError = null;
      await tap(tester, trialSubmitKey);
      expect(repo.booked, ['1231-t1']);
    });

    testWidgets('sem outra no dia: vai à semana da próxima da turma',
        (tester) async {
      await fail(tester, classId: 't2', left: trialCfcOptions.sublist(1));
      expect(find.text('Semana que vem'), findsOneWidget);
      expect(find.byKey(trialOptionKey('0104-t2')), findsOneWidget);
      expect(find.textContaining('OUTRA AULA DO DIA'), findsNothing);
      expect(find.text('Escolha outra aula'), findsOneWidget);
    });

    testWidgets('a aula ainda existe no servidor: volta, sem escolher',
        (tester) async {
      await fail(tester, classId: 't4', left: trialCfcOptions);
      expect(find.byKey(trialOptionKey('1231-t4')), findsOneWidget);
      expect(find.text('A aula está sem vaga.'), findsOneWidget);
      expect(find.text('Escolha outra aula'), findsOneWidget);
    });

    const offline = ClassDirectoryException(
      'Não foi possível agendar a experimental. Tente novamente.',
      code: 'unavailable',
    );
    const retry = Key('class-trial-failure-retry');
    final only = trialCfcOption('2026-12-31', 't4', 1);
    final noClasses = find.text('Nenhuma aula com vaga nas próximas semanas.');

    testWidgets('sem internet: a aula volta, e dá para recarregar',
        (tester) async {
      final repo =
          await pumpTrial(tester, classId: 't4', data: trialOpen([only]));
      repo
        ..bookError = offline
        ..loadError = const ClassDirectoryException('Sem conexão.');
      await tap(tester, trialSubmitKey);
      expect(noClasses, findsNothing);
      expect(find.text(offline.message), findsOneWidget);
      expect(find.byKey(trialOptionKey('1231-t4')), findsOneWidget);
      expect(find.text('Escolha outra aula'), findsOneWidget);
      expect(find.text('Confira em Treinos se a aula entrou'), findsOneWidget);
      expect(find.text('Nada foi agendado'), findsNothing);
      expectEnabled(tester, 'Agendar. Escolha outra aula antes', on: false);
      expectEnabled(tester, 'Tentar de novo');

      // Continua sem internet: a aula não some enquanto tenta.
      repo.reload = Completer();
      await tap(tester, retry);
      expect(find.byKey(trialOptionKey('1231-t4')), findsOneWidget);
      expectEnabled(tester, 'Carregando', on: false);
      repo.reload!.complete();
      await settlePalco(tester);
      expect(find.byKey(retry), findsOneWidget);

      repo.loadError = null;
      await tap(tester, retry);
      expect(find.byKey(retry), findsNothing);
      expect(find.text(offline.message), findsOneWidget);
      await tap(tester, trialOptionKey('1231-t4'));
      repo.bookError = null;
      await tap(tester, trialSubmitKey);
      expect(repo.booked, ['1231-t4']);
    });

    testWidgets('sem internet: a faixa não corta o cartão', (tester) async {
      final repo =
          await pumpTrial(tester, classId: 't4', data: trialOpen([only]));
      repo
        ..bookError = offline
        ..loadError = const ClassDirectoryException('Sem conexão.');
      await tap(tester, trialSubmitKey);
      final card = tester.getRect(find.byKey(trialOptionKey('1231-t4')));
      final band = tester.getRect(find.byType(TrialErrorBand));
      expect(band.top, greaterThanOrEqualTo(card.bottom));
    });

    testWidgets('em 320 a faixa aparece sem rolar', (tester) async {
      final repo = await pumpTrial(
        tester,
        classId: 't4',
        size: const Size(320, 568),
        safeArea: const EdgeInsets.only(top: 20),
      );
      // A folha já rolada até a aula escolhida.
      await tester.ensureVisible(find.byKey(trialOptionKey('1231-t4')));
      await settlePalco(tester);
      repo
        ..bookError = offline
        ..loadError = const ClassDirectoryException('Sem conexão.');
      await tap(tester, trialSubmitKey);
      expect(find.text(offline.message).hitTestable(), findsOneWidget);
      expect(find.text('Tentar de novo').hitTestable(), findsOneWidget);
    });

    testWidgets('a única recusada: não diz vazio antes do servidor',
        (tester) async {
      final repo =
          await pumpTrial(tester, classId: 't4', data: trialOpen([only]));
      repo
        ..bookError = full
        ..data = trialOpen(const [])
        ..reload = Completer();
      await tap(tester, trialSubmitKey);
      expect(noClasses, findsNothing);
      expect(find.text('A aula está sem vaga.'), findsOneWidget);
      expect(find.byKey(trialOptionKey('1231-t4')), findsNothing);
      repo.reload!.complete();
      await settlePalco(tester);
      expect(noClasses, findsOneWidget);
      expect(find.text('A aula está sem vaga.'), findsOneWidget);
      expect(find.byKey(retry), findsNothing);
    });

    testWidgets('a recusada não volta ao tocar na sugestão', (tester) async {
      final repo = await pumpTrial(tester, classId: 't4');
      repo
        ..bookError = full
        ..reload = Completer();
      await tap(tester, trialSubmitKey);
      await tap(tester, trialOptionKey('1231-t1'));
      expect(find.text('A aula está sem vaga.'), findsNothing);
      expect(find.byKey(trialOptionKey('1231-t4')), findsNothing);

      // A sugestão também é recusada, e a lista nova ainda não chegou.
      await tap(tester, trialSubmitKey);
      expect(find.byKey(trialOptionKey('1231-t4')), findsNothing);
      expect(find.byKey(trialOptionKey('1231-t1')), findsNothing);
      repo.reload!.complete();
      await settlePalco(tester);
    });

    testWidgets('a sugestão tocada sai da lista: nada escolhido no lugar',
        (tester) async {
      final repo = await pumpTrial(tester, classId: 't4');
      repo
        ..bookError = full
        ..reload = Completer()
        ..data = trialOpen([
          trialOption('x3', 'x', '2026-12-31', '21:30', name: 'Noturna'),
          ...trialCfcOptions.where((o) => o.date != '2026-12-31'),
        ]);
      await tap(tester, trialSubmitKey);
      await tap(tester, trialOptionKey('1231-t1'));
      expectEnabled(tester, 'Agendar Qui 31 · 18:00');
      repo.reload!.complete();
      await settlePalco(tester);
      expect(find.byKey(trialOptionKey('x3')), findsOneWidget);
      expect(find.text('Escolha outra aula'), findsOneWidget);
      expectEnabled(tester, 'Agendar. Escolha outra aula antes', on: false);
      await tap(tester, trialSubmitKey);
      expect(repo.booked, isEmpty);
    });

    testWidgets('a lista nova chega enquanto agenda outra: não troca a aula',
        (tester) async {
      final repo = await pumpTrial(tester, classId: 't4');
      repo
        ..bookError = full
        ..reload = Completer();
      await tap(tester, trialSubmitKey);
      await tap(tester, trialOptionKey('1231-t1'));
      repo
        ..bookError = null
        ..gate = Completer()
        ..data = trialOpen([trialCfcOptions.first]);
      await tap(tester, trialSubmitKey);
      repo.reload!.complete();
      await settlePalco(tester);
      expect(find.text('Qui 31 · 18:00'), findsOneWidget);
      expectEnabled(tester, 'Agendando Qui 31 · 18:00', on: false);
      repo.gate!.complete();
      await settlePalco(tester);
      expect(repo.booked, ['1231-t1']);
      expect(find.text('Quinta, 31 de dezembro'), findsOneWidget);
    });

    testWidgets('fechar enquanto a lista recarrega não estoura',
        (tester) async {
      final repo = await pumpTrial(tester, classId: 't4');
      repo
        ..bookError = full
        ..reload = Completer();
      await tap(tester, trialSubmitKey);
      await tap(tester, const Key('class-trial-close'));
      expect(find.byKey(trialSheetKey), findsNothing);
      repo.reload!.complete();
      await settlePalco(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('depois do erro a lista do dia recomeça do alto',
        (tester) async {
      final many = [
        ...trialCfcOptions,
        for (final (i, hour) in ['21:30', '22:00', '22:30'].indexed)
          trialOption('x$i', 'x$i', '2026-12-31', hour),
      ];
      await fail(tester, classId: 'x2', options: many, left: many);
      final surface = tester.getRect(find.byKey(trialSurfaceKey));
      final first = tester.getRect(find.byKey(trialOptionKey('1231-t1')));
      expect(first.top, greaterThan(surface.top + 80));
      expect(
          find.byKey(trialOptionKey('1231-t1')).hitTestable(), findsOneWidget);
    });

    testWidgets('trocar de dia limpa o erro', (tester) async {
      await fail(tester, classId: 't4');
      await tap(tester, trialDayKey('2026-12-29'));
      expect(find.text('A aula está sem vaga.'), findsNothing);
      expectEnabled(tester, 'Agendar Ter 29 · 18:00');
    });

    testWidgets('era a única: vazio, com o motivo', (tester) async {
      await fail(tester, classId: 't4', options: [only], left: const []);
      expect(find.byKey(const Key('class-trial-empty')), findsOneWidget);
      expect(find.text('A aula está sem vaga.'), findsOneWidget);
    });

    testWidgets('erro técnico não aparece cru', (tester) async {
      await fail(
        tester,
        classId: 't4',
        error: const FormatException('internal: 0xdeadbeef'),
      );
      expect(find.textContaining('0xdeadbeef'), findsNothing);
      expect(
        find.textContaining('Não foi possível agendar a experimental'),
        findsOneWidget,
      );
    });
  });
}
