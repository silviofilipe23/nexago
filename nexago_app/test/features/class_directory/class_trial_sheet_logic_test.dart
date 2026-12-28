import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/class_directory/domain/class_directory.dart';
import 'package:nexago_app/features/class_directory/domain/class_trial.dart';
import 'package:nexago_app/features/class_directory/domain/class_trial_sheet.dart';
import 'package:nexago_app/features/class_directory/infrastructure/class_directory_repository.dart';

import 'class_trial_test_support.dart';

const _today = trialToday;
const _mid = 'intermediario';

void main() {
  final options = trialCfcOptions;
  ClassTrialOption option(String id) =>
      options.firstWhere((o) => o.sessionId == id);

  group('semanas da janela', () {
    List<int> sizes(String today) =>
        [for (final w in trialWeeks(const [], today: today)) w.days.length];

    test('de hoje até 21 dias depois, de segunda a domingo', () {
      final weeks = trialWeeks(options, today: _today);
      expect([for (final w in weeks) w.days.length], [7, 7, 7, 1]);
      expect(weeks.first.days.first.date, _today);
      expect(weeks.last.days.last.date, '2027-01-18');
    });

    test('começando na quarta e no domingo, as pontas são cortadas', () {
      expect(sizes('2026-12-30'), [5, 7, 7, 3]);
      expect(sizes('2027-01-03'), [1, 7, 7, 7]);
    });

    test('atravessa mês e ano sem pular nem repetir dia', () {
      for (final today in ['2026-12-28', '2027-02-17', '2028-02-20']) {
        final days = [
          for (final w in trialWeeks(const [], today: today))
            for (final d in w.days) d.date,
        ];
        expect(days.length, kTrialWindowDays + 1);
        expect(days.toSet().length, days.length);
        expect(days, [...days]..sort());
      }
    });

    test('títulos', () {
      List<String> titles(String today) =>
          [for (final w in trialWeeks(const [], today: today)) w.title];
      expect(titles(_today), [
        'Esta semana',
        'Semana que vem',
        '11 a 17 de janeiro',
        'Segunda, 18 de janeiro',
      ]);
      expect(titles('2027-01-03').first, 'Esta semana');
      expect(
        titles('2027-01-13')[2],
        '25 a 31 de janeiro',
      );
      expect(
        titles('2027-02-10')[2],
        '22 a 28 de fevereiro',
      );
      expect(
        titles('2027-03-15')[2],
        '29 de março a 4 de abril',
      );
    });

    test('só a última semana de um dia avisa até quando vai a janela', () {
      bool lonely(String today, int i) =>
          trialWeeks(const [], today: today)[i].endsWindowAlone;
      expect(lonely(_today, 3), isTrue);
      expect(lonely(_today, 0), isFalse);
      expect(lonely('2027-01-03', 0), isFalse);
    });

    test('aula fora da janela contada pelo aparelho continua alcançável', () {
      final weeks = trialWeeks(options, today: '2026-12-27');
      expect(weeks.last.days.last.date, '2027-01-18');
      expect(trialWeeks(options, today: '2027-01-02').first.days.first.date,
          _today);
    });

    test('data ilegível não derruba a régua', () {
      final weeks = trialWeeks(
        [trialOption('x', 'c', 'amanhã', '10:00')],
        today: _today,
      );
      expect(weeks.length, 4);
    });

    test('em que semana está o dia', () {
      final weeks = trialWeeks(options, today: _today);
      expect(trialWeekIndexOf(weeks, '2026-12-31'), 0);
      expect(trialWeekIndexOf(weeks, '2027-01-04'), 1);
      expect(trialWeekIndexOf(weeks, '2027-01-18'), 3);
      expect(trialWeekIndexOf(weeks, null), 0);
    });
  });

  group('dia da régua', () {
    TrialDay day(String date, {String? level = _mid}) =>
        trialWeeks(options, today: _today, athleteLevel: level)
            .expand((w) => w.days)
            .firstWhere((d) => d.date == date);

    test('com aula: soma as vagas e marca o nível do atleta', () {
      final today = day(_today);
      expect(
        (today.label, today.number, today.signal),
        ('Hoje', '28', '3 vagas'),
      );
      expect(today.hasAthleteLevel, isTrue);
      expect(today.semanticLabel, 'Hoje, seu nível, 3 vagas');
      final thursday = day('2026-12-31');
      expect((thursday.label, thursday.signal), ('Qui', '6 vagas'));
      expect(thursday.hasAthleteLevel, isFalse);
      expect(thursday.semanticLabel, 'Quinta, 31, 6 vagas');
      expect(day('2026-12-29').label, 'Amanhã');
    });

    test('sem aula: nome curto e não tocável', () {
      final d = day('2026-12-30');
      expect(d.hasClass, isFalse);
      expect(d.label, 'Qua');
      expect(d.semanticLabel, 'Quarta, 30, sem aula com vaga');
    });

    test('atleta sem nível: nenhum dia marcado', () {
      expect(day(_today, level: null).hasAthleteLevel, isFalse);
      expect(
        trialWeeks(options, today: _today).any((w) => w.hasAthleteLevel),
        isFalse,
      );
    });

    test('a semana diz se tem aula do nível', () {
      final weeks =
          trialWeeks(options, today: _today, athleteLevel: 'avancado');
      expect([for (final w in weeks) w.hasAthleteLevel],
          [true, false, true, false]);
    });
  });

  group('escolha', () {
    test('abre na turma do detalhe', () {
      final c = trialChoice(options, classId: 't4');
      expect(c.day, '2026-12-31');
      expect(c.selected?.sessionId, '1231-t4');
      expect(c.options.length, 2);
    });

    test('sem turma, na primeira aula de todas', () {
      expect(trialChoice(options).selected?.sessionId, '1228-t2');
    });

    test('tocar num dia: a do nível do atleta, senão a primeira', () {
      expect(
        trialPickOn(options, '2026-12-31', 'avancado')?.sessionId,
        '1231-t4',
      );
      expect(trialPickOn(options, '2026-12-31', _mid)?.sessionId, '1231-t1');
      expect(trialPickOn(options, '2026-12-31', null)?.sessionId, '1231-t1');
      expect(trialPickOn(options, '2026-12-30', _mid), isNull);
    });

    test('a escolhida sumiu da lista: fica no dia, sem escolher outra', () {
      final left = trialOptionsWithout(options, {'1231-t4'});
      final c = trialChoice(left, day: '2026-12-31', sessionId: '1231-t4');
      expect(c.day, '2026-12-31');
      expect(c.options.single.sessionId, '1231-t1');
      expect(c.selected, isNull);
    });

    test('a escolhida sumiu e o dia esvaziou: o da turma, sem escolher', () {
      final left = trialOptionsWithout(options, {'1229-t1'});
      final c = trialChoice(
        left,
        classId: 't4',
        day: '2026-12-29',
        sessionId: '1229-t1',
      );
      expect(c.day, '2026-12-31');
      expect(c.selected, isNull);
    });

    test('ao desmarcar, a aula volta oferecida', () {
      TrialChoice back(List<ClassTrialOption> all) =>
          trialChoice(all, day: '2026-12-31', offeredId: '1231-t4');
      expect(back(options).selected?.sessionId, '1231-t4');
      // Sem ela na lista, a primeira do dia; sem o dia, a da turma.
      expect(
        back(trialOptionsWithout(options, {'1231-t4'})).selected?.sessionId,
        '1231-t1',
      );
      expect(
        back(trialOptionsWithout(options, {'1231-t4', '1231-t1'}))
            .selected
            ?.sessionId,
        '1228-t2',
      );
    });

    test('lista vazia', () {
      final c = trialChoice(const [], classId: 't1');
      expect((c.day, c.selected), (null, null));
      expect(c.options, isEmpty);
    });
  });

  group('depois de uma falha', () {
    TrialChoice after(List<ClassTrialOption> all, ClassTrialOption failed) =>
        trialChoice(
          trialOptionsWithout(all, {failed.sessionId}),
          day: failed.date,
          failed: failed,
        );

    test('com outra aula no dia: ela aparece e nada fica escolhido', () {
      final c = after(options, option('1231-t4'));
      expect(c.day, '2026-12-31');
      expect(c.options.single.sessionId, '1231-t1');
      expect(c.selected, isNull);
      expect(c.isSameDayAs(option('1231-t4')), isTrue);
    });

    test('sem outra no dia: a próxima da mesma turma', () {
      final c = after(options, option('0104-t2'));
      expect(c.day, '2027-01-08');
      expect(c.selected, isNull);
      expect(c.isSameDayAs(option('0104-t2')), isFalse);
    });

    test('a última da turma falhou: volta para uma anterior dela', () {
      expect(after(options, option('0118-t2')).day, _today);
    });

    test('turma sem outra aula: a primeira de todas', () {
      final all = [
        trialOption('a', 'c1', '2026-12-29', '10:00'),
        trialOption('b', 'c2', '2026-12-30', '10:00'),
      ];
      expect(after(all, all.last).day, '2026-12-29');
    });

    test('era a única: lista vazia', () {
      final only = [trialOption('a', 'c1', '2026-12-29', '10:00')];
      expect(after(only, only.single).options, isEmpty);
    });

    test('escolher de novo vale mais que a falha', () {
      final c = trialChoice(
        options,
        sessionId: '1231-t1',
        failed: option('1231-t4'),
      );
      expect(c.selected?.sessionId, '1231-t1');
    });
  });

  group('textos', () {
    test('dia por extenso', () {
      expect(trialLongDay(_today, _today), 'Hoje, 28 de dezembro');
      expect(trialLongDay('2026-12-29', _today), 'Amanhã, 29 de dezembro');
      expect(trialLongDay('2027-01-01', _today), 'Sexta, 1 de janeiro');
      expect(trialLongDay('???', _today), '???');
    });

    test('fim da janela', () {
      expect(trialWindowEndLabel(_today), 'Seg 18 jan');
      expect(trialWindowDates(_today).length, kTrialWindowDays + 1);
    });

    test('aula para o leitor de tela', () {
      expect(
        trialOptionSemanticLabel(
          option('1228-t2'),
          today: _today,
          athleteLevel: _mid,
        ),
        'Hoje, 28 de dezembro, 19:00 às 20:30. Vôlei Intermediário A, nível '
        'Intermediário, seu nível. Bruno Lima, Quadra 2. 3 vagas',
      );
      expect(
        trialOptionSemanticLabel(
          trialOption('x', 'c', '2026-12-29', '10:00', name: 'Aberta'),
          today: _today,
        ),
        'Amanhã, 29 de dezembro, 10:00. Aberta. 2 vagas',
      );
    });

    test('etiqueta do nível', () {
      expect(
          trialLevelTag(option('1228-t2'), _mid), 'Intermediário · seu nível');
      expect(trialLevelTag(option('1228-t2'), null), 'Intermediário');
      expect(trialLevelTag(trialCtBooked, _mid), 'Todos os níveis');
      expect(
        trialLevelTag(trialOption('x', 'c', _today, '10:00'), _mid),
        '',
      );
    });

    test('título e subtítulo da folha', () {
      expect(trialSheetTitle(trialCfc, null), 'Experimental grátis');
      expect(trialSheetSubtitle(trialCfc), 'Arena CFC · 1,2 km');
      const paid = ClassProviderDetail(
        kind: ClassProviderKind.arena,
        id: 'x',
        name: 'Arena X',
        trial: DirectoryTrial(priceReais: 40),
      );
      expect(trialSheetTitle(paid, null), r'Experimental R$ 40');
      expect(trialSheetSubtitle(paid), 'Arena X');
      expect(
        trialSheetTitle(
          trialCt,
          TrialBooking(option: trialCtBooked, pending: true, canCancel: true),
        ),
        'Experimental agendada',
      );
      expect(
        trialSheetTitle(
          trialCt,
          TrialBooking(option: trialCtBooked, pending: false, canCancel: true),
        ),
        'Experimental confirmada',
      );
    });
  });

  group('doca', () {
    final o = option('1228-t2');

    test('com aula escolhida', () {
      final d = trialDock(o, bookInApp: true, hasPhone: true);
      expect(
        (d.title, d.subtitle, d.actionLabel, d.enabled, d.semanticLabel),
        (
          'Seg 28 · 19:00',
          'Vôlei Intermediário A',
          'Agendar',
          true,
          'Agendar Seg 28 · 19:00',
        ),
      );
    });

    test('salvando', () {
      final d = trialDock(o, bookInApp: true, hasPhone: true, saving: true);
      expect((d.actionLabel, d.enabled, d.saving), ('Agendando', false, true));
    });

    test('depois do erro', () {
      final d = trialDock(null, bookInApp: true, hasPhone: true);
      expect(
        (d.title, d.subtitle, d.actionLabel, d.enabled, d.semanticLabel),
        (
          'Escolha outra aula',
          'Nada foi agendado',
          'Agendar',
          false,
          'Agendar. Escolha outra aula antes',
        ),
      );
    });

    test('sem resposta do servidor não afirma que nada foi agendado', () {
      final d =
          trialDock(null, bookInApp: true, hasPhone: true, unanswered: true);
      expect(
        (d.title, d.subtitle, d.enabled),
        (
          'Escolha outra aula',
          'Confira em Treinos se a aula entrou',
          false,
        ),
      );
    });

    test('recusa é a regra do servidor; queda de rede não diz nada', () {
      for (final code in ['failed-precondition', 'already-exists', null]) {
        expect(
          ClassDirectoryException('x', code: code).isRefusal,
          isTrue,
          reason: '$code',
        );
      }
      for (final code in [
        'unavailable',
        'deadline-exceeded',
        'internal',
        'unknown',
        'cancelled',
      ]) {
        expect(
          ClassDirectoryException('x', code: code).isRefusal,
          isFalse,
          reason: code,
        );
      }
    });

    test('servidor antigo: pelo WhatsApp, desligado sem telefone', () {
      final d = trialDock(o, bookInApp: false, hasPhone: true);
      expect(
        (d.actionLabel, d.enabled, d.viaWhatsApp),
        ('Confirmar pelo WhatsApp', true, true),
      );
      final off = trialDock(o, bookInApp: false, hasPhone: false);
      expect((off.enabled, off.subtitle), (false, 'Sem contato publicado'));
    });
  });

  group('marcada', () {
    ClassTrialOptions server(String? status, String? id) => ClassTrialOptions(
          bookInApp: true,
          booked: trialCtBooked,
          bookedStatus: status,
          bookingId: id,
        );

    test('CT pendente e confirmado podem desmarcar com o id do pedido', () {
      final pending = trialBookingOf(trialCt, server('pending', 'b1'));
      expect((pending?.pending, pending?.canCancel), (true, true));
      final confirmed = trialBookingOf(trialCt, server('confirmed', 'b1'));
      expect((confirmed?.pending, confirmed?.canCancel), (false, true));
      expect(
          trialBookingOf(trialCt, server('pending', null))?.canCancel, isFalse);
    });

    test('arena desmarca em Treinos', () {
      final b = trialBookingOf(trialCfc, server('confirmed', null));
      expect((b?.pending, b?.canCancel), (false, false));
    });

    test('nada marcado', () {
      expect(trialBookingOf(trialCfc, null), isNull);
      expect(
        trialBookingOf(trialCfc, ClassTrialOptions(bookInApp: true)),
        isNull,
      );
    });

    test('recém-marcada vale até o servidor devolver a mesma aula', () {
      const empty = ClassTrialOptions(bookInApp: true);
      final fresh = trialBookingOf(trialCt, empty, justBooked: trialCtBooked);
      expect((fresh?.pending, fresh?.canCancel), (true, true));
      final arena = trialBookingOf(trialCfc, empty, justBooked: o228);
      expect((arena?.pending, arena?.canCancel), (false, false));
      final back = trialBookingOf(
        trialCt,
        server('confirmed', 'b1'),
        justBooked: trialCtBooked,
      );
      expect(back?.pending, isFalse);
    });

    test('o que vem depois', () {
      final arena = trialBookingOf(trialCfc, null, justBooked: o228)!;
      expect(
        trialBookedNote(arena),
        'Se não puder ir, desmarque em Treinos com “Não vou”. A vaga volta '
        'para a turma.',
      );
      final ct = trialBookingOf(trialCt, server('pending', 'b1'))!;
      expect(
        trialBookedNote(ct),
        'A vaga já está reservada. Você recebe um aviso quando o centro '
        'confirmar.',
      );
      expect(
        trialBookedNote(ct, asking: true),
        'Se desmarcar, a vaga volta para a turma e você pode escolher outra '
        'aula.',
      );
      expect(
        trialBookedNote(
          trialBookingOf(trialCt, server('confirmed', 'b1'))!,
        ),
        'Se não puder ir, desmarque aqui. A vaga volta para a turma.',
      );
    });
  });

  group('onde é', () {
    test('arena: o endereço do cadastro', () {
      expect(
        trialPlaceLine(trialCfc, o228),
        'Av. Beira-Rio, 1200 · Praia de Belas',
      );
      expect(
        Uri.parse(trialDirectionsUrl(trialCfc, o228)).queryParameters['query'],
        'Arena CFC, Av. Beira-Rio, 1200 · Praia de Belas',
      );
    });

    test('CT com mais de um local: o da aula', () {
      const ct = ClassProviderDetail(
        kind: ClassProviderKind.center,
        id: 'c',
        name: 'CT Dois',
        city: 'Porto Alegre',
        places: [
          DirectoryPlace(name: 'Areia Norte', address: 'Rua A, 1'),
          DirectoryPlace(name: 'Areia Sul', address: 'Rua B, 2'),
        ],
      );
      ClassTrialOption at(String place) =>
          trialOption('x', 'c', _today, '10:00', place: place);
      expect(trialPlaceLine(ct, at('Areia Sul')), 'Rua B, 2');
      // Endereço de outro local seria pior do que nenhum.
      expect(trialPlaceLine(ct, at('Areia Leste')), 'Areia Leste');
      expect(trialPlaceLine(ct, at('')), 'CT Dois');
    });

    test('sem local cadastrado, procura pelo nome e pela cidade', () {
      const d = ClassProviderDetail(
        kind: ClassProviderKind.arena,
        id: 'x',
        name: 'Arena X',
        city: 'Gramado',
      );
      expect(
        Uri.parse(trialDirectionsUrl(d, o228)).queryParameters['query'],
        'Arena X, Gramado',
      );
    });

    test('calendário', () {
      final q = Uri.parse(trialCalendarUrl(trialCfc, o228)!).queryParameters;
      expect(q['text'], 'Aula experimental · Vôlei Intermediário A');
      expect(q['dates'], '20261228T190000/20261228T203000');
      expect(q['details'], 'Bruno Lima · Quadra 2');
      expect(q['location'], 'Arena CFC, Av. Beira-Rio, 1200 · Praia de Belas');
      final noEnd = trialOption('x', 'c', _today, '10:00');
      expect(
        Uri.parse(trialCalendarUrl(trialCfc, noEnd)!).queryParameters['dates'],
        '20261228T100000/20261228T110000',
      );
    });
  });
}

final o228 = trialCfcOptions.firstWhere((o) => o.sessionId == '1228-t2');
