import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/class_directory/domain/class_trial.dart';
import 'package:nexago_app/features/class_directory/infrastructure/class_directory_repository.dart';

import 'class_provider_palco_test_support.dart';
import 'class_trial_test_support.dart';

void main() {
  setUpAll(loadClassDirectoryFonts);

  group('contrato', () {
    test('lê a resposta e agrupa por dia', () {
      final o = ClassTrialOptions.fromMap({
        'booking': 'app',
        'options': [
          for (final (id, date, time) in [
            ('s1', '2026-10-22', '19:00'),
            ('s2', '2026-10-22', '07:00'),
            ('s3', '2026-10-29', '19:00'),
          ])
            {
              'sessionId': id,
              'classId': 'c$id',
              'className': 'Turma',
              'date': date,
              'startTime': time,
              'spotsLeft': 2,
            },
        ],
      });
      expect(o.bookInApp, isTrue);
      expect(o.booked, isNull);
      expect(trialDays(o.options), ['2026-10-22', '2026-10-29']);
      expect(
        trialOptionsOn(o.options, '2026-10-22').map((o) => o.sessionId),
        ['s2', 's1'],
      );
      expect(initialTrialOption(o.options, 'cs2')?.sessionId, 's2');
      expect(initialTrialOption(o.options, 'zz')?.sessionId, 's1');
      expect(initialTrialOption(const [], null), isNull);
      expect(trialOptionWhen(o.options.first), 'Qui 22 · 19:00');
    });

    test('servidor antigo: a mensagem leva dia e hora', () {
      final o = ClassTrialOptions.fromMap(const {'booking': 'contact'});
      expect(o.bookInApp, isFalse);
      expect(
        classTrialContactMessage(trialCt, trialCtBooked),
        contains('turma Funcional na areia, dia 30/12 às 07:00'),
      );
    });
  });

  group('escolher', () {
    testWidgets('abre na aula da turma do detalhe', (tester) async {
      await pumpTrial(tester, classId: 't2');
      expect(find.byKey(trialSheetKey), findsOneWidget);
      expect(trialFreeTitle, findsOneWidget);
      expect(find.text('Arena CFC · 1,2 km'), findsOneWidget);
      expect(find.byKey(trialOptionKey('1228-t2')), findsOneWidget);
      expect(find.text('Hoje, 28 de dezembro'), findsOneWidget);
      expect(find.text('Seg 28 · 19:00'), findsOneWidget);
      expect(find.text('Esta semana'), findsOneWidget);
      expectEnabled(tester, 'Agendar Seg 28 · 19:00');
      expect(
        semanticsOf(tester, 'Hoje, seu nível, 3 vagas')
            .flagsCollection
            .isSelected,
        Tristate.isTrue,
      );
    });

    testWidgets('dia sem aula com vaga não é tocável', (tester) async {
      await pumpTrial(tester, classId: 't2');
      expectEnabled(tester, 'Quarta, 30, sem aula com vaga', on: false);
      await tap(tester, trialDayKey('2026-12-30'));
      expect(find.text('Seg 28 · 19:00'), findsOneWidget);
    });

    testWidgets('dia com duas aulas: as duas à vista e a folha não muda',
        (tester) async {
      await pumpTrial(tester, classId: 't2', level: 'avancado');
      final height = tester.getSize(find.byKey(trialSurfaceKey)).height;
      await tap(tester, trialDayKey('2026-12-31'));
      // Entra a do nível do atleta, e não a primeira.
      expect(find.text('Qui 31 · 20:00'), findsOneWidget);
      expect(
          find.byKey(trialOptionKey('1231-t1')).hitTestable(), findsOneWidget);
      expect(
          find.byKey(trialOptionKey('1231-t4')).hitTestable(), findsOneWidget);
      expect(tester.getSize(find.byKey(trialSurfaceKey)).height, height);

      await tap(tester, trialOptionKey('1231-t1'));
      expect(find.text('Qui 31 · 18:00'), findsOneWidget);
      expectEnabled(tester, 'Agendar Qui 31 · 18:00');
    });

    testWidgets('três aulas no dia rolam dentro da área delas', (tester) async {
      final many = [
        ...trialCfcOptions,
        trialOption('x3', 'x', '2026-12-31', '21:30', name: 'Noturna'),
      ];
      await pumpTrial(tester, classId: 't2', data: trialOpen(many));
      final height = tester.getSize(find.byKey(trialSurfaceKey)).height;
      await tap(tester, trialDayKey('2026-12-31'));
      expect(tester.getSize(find.byKey(trialSurfaceKey)).height, height);
      double at(String id) =>
          tester.getTopLeft(find.byKey(trialOptionKey(id))).dy;
      final sheet = tester.getTopLeft(find.byKey(trialSurfaceKey));
      final first = at('1231-t1');
      await tester.drag(
        find.byKey(trialOptionKey('1231-t4')),
        const Offset(0, -200),
      );
      await settlePalco(tester);
      expect(at('1231-t1'), lessThan(first));

      // Para baixo com a lista rolada: volta a lista, e não desce a folha.
      await tester.drag(
          find.byKey(trialOptionKey('1231-t4')), const Offset(0, 300));
      await settlePalco(tester);
      expect(at('1231-t1'), first);
      expect(tester.getTopLeft(find.byKey(trialSurfaceKey)), sheet);

      await tester.drag(
        find.byKey(trialOptionKey('1231-t4')),
        const Offset(0, -200),
      );
      await settlePalco(tester);
      await tap(tester, trialOptionKey('x3'));
      expect(find.text('Qui 31 · 21:30'), findsOneWidget);
    });

    testWidgets('esmaece embaixo só quando há aula escondida', (tester) async {
      final many = [
        ...trialCfcOptions,
        trialOption('x3', 'x', '2026-12-31', '21:30', name: 'Noturna'),
      ];
      await pumpTrial(tester, classId: 't2', data: trialOpen(many));
      expect(trialScrollFade, findsNothing);
      await tap(tester, trialDayKey('2026-12-31'));
      await settlePalco(tester);
      expect(trialScrollFade, findsOneWidget);
      await tester.drag(
        find.byKey(trialOptionKey('1231-t4')),
        const Offset(0, -200),
      );
      await settlePalco(tester);
      expect(trialScrollFade, findsNothing);
    });

    for (final (width, least) in [
      (390.0, 52.0),
      (375.0, 49.8),
      (320.0, 42.0)
    ]) {
      testWidgets('sete dias com aula em ${width.round()}: alvo do dia',
          (tester) async {
        await pumpTrial(
          tester,
          classId: 't2',
          data: trialOpen([
            for (var day = 4; day <= 10; day++)
              trialCfcOption('2027-01-${'$day'.padLeft(2, '0')}', 't2', 2),
          ]),
          size: Size(width, 780),
        );
        final target = find.descendant(
          of: find.byKey(trialDayKey('2027-01-06')),
          matching: find.byType(InkWell),
        );
        final rect = tester.getRect(target);
        expect(rect.width, greaterThanOrEqualTo(least));
        expect(rect.height, greaterThanOrEqualTo(44));
        // O vão entre dois dias também é tocável.
        await tester.tapAt(rect.centerRight - const Offset(1, 0));
        await settlePalco(tester);
        expect(find.text('Qua 6 · 19:00'), findsOneWidget);
      });
    }

    testWidgets('experimental paga: o preço no título', (tester) async {
      await pumpTrial(
        tester,
        detail: palcoLongTrial,
        data: trialOpen([trialCtBooked]),
      );
      expect(
        find.descendant(
          of: find.byKey(trialSheetKey),
          matching: find.text(r'Experimental R$ 149,90'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('troca de semana pela seta e pelo arrasto', (tester) async {
      await pumpTrial(tester, classId: 't2');
      expectEnabled(tester, 'Semana anterior', on: false);
      await tap(tester, const Key('class-trial-week-next'));
      expect(find.text('Semana que vem'), findsOneWidget);
      await tester.drag(
          find.byKey(trialDayKey('2027-01-07')), const Offset(-300, 0));
      await settlePalco(tester);
      expect(find.text('11 a 17 de janeiro'), findsOneWidget);
      await tap(tester, trialDayKey('2027-01-12'));
      expect(find.text('Ter 12 · 18:00'), findsOneWidget);
      await tap(tester, const Key('class-trial-week-next'));
      expect(find.text('Segunda, 18 de janeiro'), findsOneWidget);
      expect(
        find.text('Os horários abrem com até 21 dias de antecedência.'),
        findsOneWidget,
      );
      expectEnabled(tester, 'Próxima semana', on: false);
    });

    testWidgets('a régua abre na semana da turma', (tester) async {
      final later =
          trialCfcOptions.where((o) => o.date.compareTo('2027-01-07') >= 0);
      await pumpTrial(tester, classId: 't2', data: trialOpen([...later]));
      expect(find.text('Semana que vem'), findsOneWidget);
      expect(find.text('Sex 8 · 19:00'), findsOneWidget);
    });

    testWidgets('sem nível no perfil: sem legenda', (tester) async {
      await pumpTrial(tester, classId: 't2', level: null);
      expect(find.text('Seu nível'), findsNothing);
      expect(find.text('Sem aula com vaga'), findsOneWidget);
    });
  });

  group('agendar', () {
    testWidgets('arena: a folha vira a confirmada e não pisca', (tester) async {
      final repo = await pumpTrial(tester, classId: 't2');
      repo.afterBooking = trialBooked(trialCfcOptions.first);
      repo.reload = Completer();
      final height = tester.getSize(find.byKey(trialSurfaceKey)).height;
      await tap(tester, trialSubmitKey);
      expect(repo.booked, ['1228-t2']);
      expect(find.byKey(trialBookedKey), findsOneWidget);
      expect(find.text('Experimental confirmada'), findsOneWidget);
      expect(find.text('Como chegar'), findsOneWidget);
      expect(find.text('Pôr no calendário'), findsOneWidget);
      expect(
        find.text(
          'Se não puder ir, desmarque em Treinos com “Não vou”. A vaga volta '
          'para a turma.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(trialCancelKey), findsNothing);
      expect(find.byKey(trialSubmitKey), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      expect(tester.getSize(find.byKey(trialSurfaceKey)).height, height);

      repo.reload!.complete();
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(find.byKey(trialBookedKey), findsOneWidget);
      }
      expect(repo.loads, 2);
    });

    testWidgets('ver nos meus treinos fecha a folha e abre Treinos',
        (tester) async {
      await pumpTrial(tester, data: trialBooked(trialCfcOptions.first));
      await tap(tester, const Key('class-trial-open-trainings'));
      expect(find.byKey(trialSheetKey), findsNothing);
      expect(find.text('meus treinos'), findsOneWidget);
    });

    testWidgets('não fecha enquanto salva', (tester) async {
      final repo = await pumpTrial(tester, classId: 't4');
      repo.gate = Completer();
      await tap(tester, trialSubmitKey);
      expect(find.text('Agendando'), findsOneWidget);
      expectEnabled(tester, 'Agendando Qui 31 · 20:00', on: false);

      await tester.tapAt(const Offset(195, 80));
      await settlePalco(tester);
      await tester.binding.handlePopRoute();
      await settlePalco(tester);
      await tester.drag(trialFreeTitle, const Offset(0, 500));
      await settlePalco(tester);
      await tap(tester, const Key('class-trial-close'));
      expect(find.byKey(trialSheetKey), findsOneWidget);
      // Régua e cartões travados.
      await tester.tap(find.byKey(trialDayKey('2026-12-29')),
          warnIfMissed: false);
      await settlePalco(tester);
      expect(find.text('Qui 31 · 20:00'), findsOneWidget);
      await tester.tap(find.byKey(trialOptionKey('1231-t1')),
          warnIfMissed: false);
      await settlePalco(tester);
      expect(find.text('Qui 31 · 20:00'), findsOneWidget);
      expect(find.text('Qui 31 · 18:00'), findsNothing);

      repo.gate!.complete();
      await settlePalco(tester);
      expect(find.byKey(trialBookedKey), findsOneWidget);
      expect(repo.booked, ['1231-t4']);
    });

    testWidgets('dois toques em Agendar marcam uma vez só', (tester) async {
      final repo = await pumpTrial(tester, classId: 't2');
      repo.gate = Completer();
      await tester.tap(find.byKey(trialSubmitKey));
      await tester.tap(find.byKey(trialSubmitKey), warnIfMissed: false);
      await tester.pump();
      await tester.tap(find.byKey(trialSubmitKey), warnIfMissed: false);
      repo.gate!.complete();
      await settlePalco(tester);
      expect(repo.booked, ['1228-t2']);
    });

    testWidgets('defeito do app ao agendar não trava a folha', (tester) async {
      final repo = await pumpTrial(tester, classId: 't2');
      repo.bookError = StateError('defeito');
      final errors = <Object>[];
      await runZonedGuarded(
        () => tester.tap(find.byKey(trialSubmitKey)),
        (e, _) => errors.add(e),
      );
      await settlePalco(tester);
      expect(errors.single, isStateError);
      expectEnabled(tester, 'Agendar Seg 28 · 19:00');
      await tap(tester, const Key('class-trial-close'));
      expect(find.byKey(trialSheetKey), findsNothing);
    });

    testWidgets('CT: a lista falhou depois de agendar e ainda desmarca',
        (tester) async {
      final offer = trialOption('ct-3012', 'c1', '2026-12-30', '07:00');
      final repo =
          await pumpTrial(tester, detail: trialCt, data: trialOpen([offer]));
      repo
        ..afterBooking = trialBooked(offer, status: 'pending', bookingId: 'b1')
        ..loadError = const ClassDirectoryException('Sem conexão.');
      await tap(tester, trialSubmitKey);
      expect(find.text('Experimental agendada'), findsOneWidget);

      repo
        ..loadError = null
        ..afterCancel = trialOpen([offer]);
      await tap(tester, trialCancelKey);
      await tap(tester, trialConfirmCancelKey);
      expect(repo.canceled, ['norte/b1']);
      expect(find.byKey(trialBookedKey), findsNothing);
      expectEnabled(tester, 'Agendar Qua 30 · 07:00');
    });

    testWidgets('CT: agenda, espera o centro e desmarca', (tester) async {
      final offer = trialOption(
        'ct-3012',
        'c1',
        '2026-12-30',
        '07:00',
        end: '08:00',
        name: 'Funcional na areia',
        place: 'Unidade Moinhos',
      );
      final repo =
          await pumpTrial(tester, detail: trialCt, data: trialOpen([offer]));
      repo.afterBooking =
          trialBooked(offer, status: 'pending', bookingId: 'b1');
      await tap(tester, trialSubmitKey);
      expect(repo.booked, ['norte/ct-3012']);
      expect(find.text('Experimental agendada'), findsOneWidget);
      expect(find.text('AGUARDANDO CONFIRMAÇÃO DO CENTRO'), findsOneWidget);
      expect(
        find.text(
          'A vaga já está reservada. Você recebe um aviso quando o centro '
          'confirmar.',
        ),
        findsOneWidget,
      );
      expect(find.text('Ver nos meus treinos'), findsOneWidget);

      await tap(tester, trialCancelKey);
      expect(find.text('Ver nos meus treinos'), findsNothing);
      expect(
        find.text(
          'Se desmarcar, a vaga volta para a turma e você pode escolher outra '
          'aula.',
        ),
        findsOneWidget,
      );
      await tap(tester, const Key('class-trial-keep'));
      expect(find.text('Ver nos meus treinos'), findsOneWidget);
      expect(repo.canceled, isEmpty);

      await tap(tester, trialCancelKey);
      repo.afterCancel = trialOpen([offer]);
      await tap(tester, trialConfirmCancelKey);
      expect(repo.canceled, ['norte/b1']);
      expect(find.byKey(trialBookedKey), findsNothing);
      expect(find.text('Qua 30 · 07:00'), findsOneWidget);
      expectEnabled(tester, 'Agendar Qua 30 · 07:00');
    });
  });

  group('já marcada', () {
    testWidgets('arena abre na confirmada', (tester) async {
      await pumpTrial(tester, data: trialBooked(trialCfcOptions.first));
      expect(find.byKey(trialBookedKey), findsOneWidget);
      expect(find.text('Experimental confirmada'), findsOneWidget);
      expect(find.byKey(trialCancelKey), findsNothing);
      expect(find.byKey(trialSubmitKey), findsNothing);
    });

    testWidgets('CT confirmado ainda pode desmarcar', (tester) async {
      await pumpTrial(
        tester,
        detail: trialCt,
        data: trialBooked(trialCtBooked, bookingId: 'b1'),
      );
      expect(find.text('Experimental confirmada'), findsOneWidget);
      expect(find.text('AGUARDANDO CONFIRMAÇÃO DO CENTRO'), findsNothing);
      expect(find.byKey(trialCancelKey), findsOneWidget);
    });

    testWidgets('CT confirmado também põe no calendário', (tester) async {
      await pumpTrial(
        tester,
        detail: trialCt,
        data: trialBooked(trialCtBooked, bookingId: 'b1'),
      );
      final opened = recordOpenedUrls(tester);
      await tap(tester, const Key('class-trial-calendar'));
      expect(opened.single, contains('calendar.google.com'));
    });

    testWidgets('CT pendente ainda não oferece o calendário', (tester) async {
      await pumpTrial(
        tester,
        detail: trialCt,
        data: trialBooked(trialCtBooked, status: 'pending', bookingId: 'b1'),
      );
      expect(find.byKey(const Key('class-trial-calendar')), findsNothing);
    });

    testWidgets('dois toques em Desmarcar pedem uma vez só', (tester) async {
      final repo = await pumpTrial(
        tester,
        detail: trialCt,
        data: trialBooked(trialCtBooked, status: 'pending', bookingId: 'b1'),
      );
      repo
        ..cancelGate = Completer()
        ..afterCancel = trialOpen([trialCtBooked]);
      await tap(tester, trialCancelKey);
      await tester.tap(find.byKey(trialConfirmCancelKey));
      await tester.tap(find.byKey(trialConfirmCancelKey), warnIfMissed: false);
      await tester.pump();
      await tester.tap(find.byKey(trialConfirmCancelKey), warnIfMissed: false);
      expect(find.text('Desmarcando'), findsOneWidget);
      repo.cancelGate!.complete();
      await settlePalco(tester);
      expect(repo.canceled, ['norte/b1']);
      expect(find.text('Qua 30 · 07:00'), findsOneWidget);
    });

    testWidgets('defeito do app ao desmarcar não trava a folha',
        (tester) async {
      final repo = await pumpTrial(
        tester,
        detail: trialCt,
        data: trialBooked(trialCtBooked, status: 'pending', bookingId: 'b1'),
      );
      repo.cancelError = StateError('defeito');
      await tap(tester, trialCancelKey);
      final errors = <Object>[];
      await runZonedGuarded(
        () => tester.tap(find.byKey(trialConfirmCancelKey)),
        (e, _) => errors.add(e),
      );
      await settlePalco(tester);
      expect(errors.single, isStateError);
      expectEnabled(tester, 'Desmarcar experimental');
      await tap(tester, const Key('class-trial-close'));
      expect(find.byKey(trialSheetKey), findsNothing);
    });

    testWidgets('o centro já encerrou o pedido: volta às aulas, com o motivo',
        (tester) async {
      final offer = trialOption('ct-3012', 'c1', '2026-12-30', '07:00');
      final repo =
          await pumpTrial(tester, detail: trialCt, data: trialOpen([offer]));
      repo.afterBooking =
          trialBooked(offer, status: 'pending', bookingId: 'b1');
      await tap(tester, trialSubmitKey);
      repo
        ..cancelError =
            const ClassDirectoryException('Este pedido já foi encerrado.')
        ..data = trialBooked(offer, status: 'pending', bookingId: 'b1');
      await tap(tester, trialCancelKey);
      repo.data = trialOpen([offer]);
      await tap(tester, trialConfirmCancelKey);
      expect(find.byKey(trialBookedKey), findsNothing);
      expect(find.text('Este pedido já foi encerrado.'), findsOneWidget);
      expect(find.byKey(trialOptionKey('ct-3012')), findsOneWidget);
      expect(find.text('Escolha outra aula'), findsOneWidget);
    });

    testWidgets('sem internet ao desmarcar: a marcada fica, com o motivo',
        (tester) async {
      final repo = await pumpTrial(
        tester,
        detail: trialCt,
        data: trialBooked(trialCtBooked, status: 'pending', bookingId: 'b1'),
      );
      repo
        ..cancelError = const ClassDirectoryException(
          'Não foi possível desmarcar a experimental. Tente novamente.',
          code: 'unavailable',
        )
        ..loadError = const ClassDirectoryException('Sem conexão.');
      await tap(tester, trialCancelKey);
      await tap(tester, trialConfirmCancelKey);
      expect(find.byKey(trialBookedKey), findsOneWidget);
      expect(find.textContaining('Não foi possível'), findsOneWidget);
      expectEnabled(tester, 'Desmarcar experimental');
    });

    testWidgets('desmarcou sem a resposta chegar: a lista diz que valeu',
        (tester) async {
      final repo = await pumpTrial(
        tester,
        detail: trialCt,
        data: trialBooked(trialCtBooked, status: 'pending', bookingId: 'b1'),
      );
      await tap(tester, trialCancelKey);
      repo
        ..cancelError = const ClassDirectoryException(
          'Não foi possível desmarcar a experimental. Tente novamente.',
          code: 'deadline-exceeded',
        )
        ..data = trialOpen([trialCtBooked]);
      await tap(tester, trialConfirmCancelKey);
      expect(find.textContaining('Não foi possível'), findsNothing);
      expectEnabled(tester, 'Agendar Qua 30 · 07:00');
    });

    testWidgets('a desmarcada saiu da lista: abre com a do dia',
        (tester) async {
      final repo = await pumpTrial(
        tester,
        detail: trialCt,
        data: trialBooked(trialCtBooked, status: 'pending', bookingId: 'b1'),
      );
      repo.afterCancel =
          trialOpen([trialOption('o2', 'c2', '2026-12-30', '09:00')]);
      await tap(tester, trialCancelKey);
      await tap(tester, trialConfirmCancelKey);
      expectEnabled(tester, 'Agendar Qua 30 · 09:00');
    });

    testWidgets('erro ao desmarcar: a marcada fica, com o motivo',
        (tester) async {
      final repo = await pumpTrial(
        tester,
        detail: trialCt,
        data: trialBooked(trialCtBooked, status: 'pending', bookingId: 'b1'),
      );
      repo.cancelError = const ClassDirectoryException('A aula já começou.');
      await tap(tester, trialCancelKey);
      await tap(tester, trialConfirmCancelKey);
      expect(find.text('A aula já começou.'), findsOneWidget);
      expect(find.byKey(trialBookedKey), findsOneWidget);
      expect(find.text('Ver nos meus treinos'), findsOneWidget);
    });

    testWidgets('desmarcou mas a lista não voltou: tentar de novo',
        (tester) async {
      final repo = await pumpTrial(
        tester,
        detail: trialCt,
        data: trialBooked(trialCtBooked, status: 'pending', bookingId: 'b1'),
      );
      await tap(tester, trialCancelKey);
      repo.loadError = const ClassDirectoryException('Sem conexão.');
      await tap(tester, trialConfirmCancelKey);
      expect(find.byKey(trialBookedKey), findsNothing);
      expect(find.text('Sem conexão.'), findsOneWidget);

      repo
        ..loadError = null
        ..data = trialOpen([trialCtBooked]);
      await tap(tester, const Key('class-trial-retry'));
      expect(find.text('Qua 30 · 07:00'), findsOneWidget);
    });
  });

  group('servidor antigo', () {
    testWidgets('sem telefone, o botão fica desligado', (tester) async {
      final repo = await pumpTrial(
        tester,
        detail: palcoCfc(phone: null),
        classId: 't2',
        data: trialOpen(trialCfcOptions, bookInApp: false),
      );
      expect(find.text('Confirmar pelo WhatsApp'), findsOneWidget);
      expect(find.text('Sem contato publicado'), findsOneWidget);
      expectEnabled(
        tester,
        'Confirmar pelo WhatsApp Seg 28 · 19:00',
        on: false,
      );
      expect(repo.booked, isEmpty);
    });

    testWidgets('com telefone, abre o WhatsApp e não marca nada',
        (tester) async {
      final repo = await pumpTrial(
        tester,
        classId: 't2',
        data: trialOpen(trialCfcOptions, bookInApp: false),
      );
      final opened = recordOpenedUrls(tester);
      await tap(tester, trialSubmitKey);
      expect(repo.booked, isEmpty);
      expect(Uri.decodeFull(opened.single), contains('dia 28/12 às 19:00'));
      expect(find.byKey(trialSubmitKey), findsOneWidget);
    });
  });

  group('sem aulas', () {
    testWidgets('com telefone oferece o WhatsApp', (tester) async {
      await pumpTrial(tester, data: trialOpen(const []));
      expect(find.byKey(const Key('class-trial-empty')), findsOneWidget);
      expect(
        find.text('Nenhuma aula com vaga nas próximas semanas.'),
        findsOneWidget,
      );
      expect(find.text('Seg 18 jan'), findsOneWidget);
      expect(find.byKey(trialSubmitKey), findsNothing);
      final opened = recordOpenedUrls(tester);
      await tap(tester, const Key('class-trial-contact'));
      expect(opened.single, contains('51999990000'));
    });

    testWidgets('sem telefone não tem botão', (tester) async {
      await pumpTrial(
        tester,
        detail: palcoCfc(phone: null),
        data: trialOpen(const []),
      );
      expect(find.byKey(const Key('class-trial-empty')), findsOneWidget);
      expect(find.byKey(const Key('class-trial-contact')), findsNothing);
    });
  });

  group('carregar', () {
    testWidgets('esqueleto da altura da folha pronta', (tester) async {
      final repo = FakeTrialRepository(trialOpen(trialCfcOptions))
        ..reload = Completer();
      await pumpTrial(tester, classId: 't2', repo: repo);
      expect(find.bySemanticsLabel('Carregando horários'), findsOneWidget);
      final height = tester.getSize(find.byKey(trialSurfaceKey)).height;
      repo.reload!.complete();
      await settlePalco(tester);
      expect(find.text('Seg 28 · 19:00'), findsOneWidget);
      expect(tester.getSize(find.byKey(trialSurfaceKey)).height, height);
    });

    testWidgets('falha: mensagem do servidor, contato e tentar de novo',
        (tester) async {
      final repo = FakeTrialRepository(trialOpen(trialCfcOptions))
        ..loadError = const ClassDirectoryException('Servidor fora do ar.');
      await pumpTrial(tester, classId: 't2', repo: repo);
      expect(find.text('Servidor fora do ar.'), findsOneWidget);
      expect(find.byKey(const Key('class-trial-contact')), findsOneWidget);
      repo.loadError = null;
      await tap(tester, const Key('class-trial-retry'));
      expect(find.text('Seg 28 · 19:00'), findsOneWidget);
    });

    testWidgets('falha técnica: texto próprio, sem telefone sem contato',
        (tester) async {
      final repo = FakeTrialRepository(trialOpen(const []))
        ..loadError = const FormatException('0xdeadbeef');
      await pumpTrial(tester, detail: palcoCfc(phone: null), repo: repo);
      expect(
        find.text('Não foi possível carregar os horários.'),
        findsOneWidget,
      );
      expect(find.textContaining('0xdeadbeef'), findsNothing);
      expect(find.byKey(const Key('class-trial-contact')), findsNothing);
    });
  });

  group('fechar', () {
    testWidgets('pelo botão, tocando fora e pelo voltar', (tester) async {
      await pumpTrial(tester, classId: 't2');
      await tap(tester, const Key('class-trial-close'));
      expect(find.byKey(trialSheetKey), findsNothing);
      expect(find.byKey(const Key('class-provider-detail')), findsOneWidget);

      await openTrial(tester, classId: 't2');
      await tester.tapAt(const Offset(195, 80));
      await settlePalco(tester);
      expect(find.byKey(trialSheetKey), findsNothing);

      await openTrial(tester, classId: 't2');
      await tester.binding.handlePopRoute();
      await settlePalco(tester);
      expect(find.byKey(trialSheetKey), findsNothing);
      expect(find.byKey(const Key('class-provider-detail')), findsOneWidget);
    });

    testWidgets('arrasto curto volta, longo ou rápido fecha', (tester) async {
      await pumpTrial(tester, classId: 't2');
      final title = trialFreeTitle;
      final top = tester.getTopLeft(title);
      final finger = await tester.startGesture(tester.getCenter(title));
      await finger.moveBy(const Offset(0, 30));
      await finger.moveBy(const Offset(0, 60));
      await tester.pump();
      expect(tester.getTopLeft(title).dy, greaterThan(top.dy + 40));
      await tester.pump(const Duration(seconds: 1));
      await finger.up();
      await settlePalco(tester);
      expect(tester.getTopLeft(title), top);

      await tester.fling(title, const Offset(0, 120), 1500);
      await settlePalco(tester);
      expect(find.byKey(trialSheetKey), findsNothing);

      await openTrial(tester, classId: 't2');
      await tester.timedDrag(
        trialFreeTitle,
        const Offset(0, 300),
        const Duration(seconds: 2),
      );
      await settlePalco(tester);
      expect(find.byKey(trialSheetKey), findsNothing);
    });

    testWidgets('com menos movimento abre e fecha na hora', (tester) async {
      await pumpTrial(tester, classId: 't2', still: true);
      await tester.tap(find.byKey(const Key('class-trial-close')));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(trialSheetKey), findsNothing);
    });
  });
}
