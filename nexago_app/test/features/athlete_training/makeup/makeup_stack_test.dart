import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete_training/domain/makeup_stack.dart';

import 'makeup_fixtures.dart';

void main() {
  group('sugerida', () {
    test('é a primeira com vaga do seu professor', () {
      expect(suggestedMakeup(makeupOptions)?.sessionId, 'c4-2027-01-02');
    });

    test('sem vaga com o professor, é a primeira com vaga', () {
      final options = [
        makeupOption('c4', '2027-01-02', spots: 0),
        makeupOption('c3', '2027-01-06'),
      ];
      expect(suggestedMakeup(options)?.sessionId, 'c3-2027-01-06');
    });

    test('tudo lotado: nenhuma', () {
      expect(
        suggestedMakeup([makeupOption('c4', '2027-01-02', spots: 0)]),
        isNull,
      );
    });
  });

  group('pilha', () {
    test('uma por turma: a sugerida, as do professor, depois por data', () {
      final stack = buildMakeupStack(makeupOptions);
      expect(stack.map((c) => c.classId), ['c4', 'c2', 'c5', 'c3']);
      expect(stack.map((c) => c.shortDays), [
        'sáb',
        'ter e qui',
        'seg',
        'qua e sex',
      ]);
      expect(stack[1].longDays, 'Terças e quintas');
      expect(stack[1].next?.sessionId, 'c2-2027-01-07');
      expect(stack[1].entryLesson.sessionId, 'c2-2027-01-07');
    });

    test('três dias e domingo por último', () {
      final one = buildMakeupStack([
        makeupOption('c4', '2027-01-03'),
        makeupOption('c4', '2027-01-04'),
        makeupOption('c4', '2027-01-06'),
      ]).single;
      expect(one.longDays, 'Segundas, quartas e domingos');
      expect(one.shortDays, 'seg, qua e dom');
    });

    test('a hora da turma é a mais comum; a diferente aparece na data', () {
      final one = buildMakeupStack([
        makeupOption('c4', '2027-01-02', start: '08:00'),
        makeupOption('c4', '2027-01-09'),
        makeupOption('c4', '2027-01-16'),
      ]).single;
      expect(one.startTime, '09:00');
      expect(makeupDateTag(one, one.lessons[0], makeupToday), '08:00');
      expect(makeupDateTag(one, one.lessons[1], makeupToday), 'SÁB');
    });

    test('turma toda lotada não tem próxima e abre na primeira data', () {
      final one = buildMakeupStack([
        makeupOption('c4', '2027-01-02', spots: 0),
        makeupOption('c4', '2027-01-09', spots: 0),
      ]).single;
      expect(one.next, isNull);
      expect(one.entryLesson.sessionId, 'c4-2027-01-02');
    });

    test('aula sem turma não se junta com outra', () {
      final stack = buildMakeupStack([
        makeupOption('', '2027-01-02'),
        makeupOption('', '2027-01-04'),
      ]);
      expect(stack, hasLength(2));
    });

    test('data ilegível não derruba a pilha', () {
      final one = buildMakeupStack([makeupOption('c4', 'xx')]).single;
      expect(one.longDays, '');
      expect(makeupDayLabel('xx', makeupToday), 'xx');
      expect(makeupDateTag(one, one.lessons.single, makeupToday), '');
    });
  });

  test('a luz vem da hora de início', () {
    expect(makeupLightOf('07:59'), MakeupLight.dawn);
    expect(makeupLightOf('08:00'), MakeupLight.day);
    expect(makeupLightOf('16:59'), MakeupLight.day);
    expect(makeupLightOf('17:00'), MakeupLight.dusk);
    expect(makeupLightOf('19:59'), MakeupLight.dusk);
    expect(makeupLightOf('20:00'), MakeupLight.night);
    expect(makeupLightOf(''), MakeupLight.day);
  });

  test('rótulos de dia e de vagas', () {
    expect(makeupDayLabel('2026-12-28', makeupToday), 'Hoje');
    expect(makeupDayLabel('2026-12-29', makeupToday), 'Amanhã');
    expect(makeupDayLabel('2027-01-02', makeupToday), 'Sáb 2');
    expect(makeupLongDate('2027-01-02'), 'Sábado, 2 jan');
    expect(makeupSpotsLabel(makeupOption('c4', 'x', spots: 0)), 'Lotada');
    expect(makeupSpotsLabel(makeupOption('c4', 'x', spots: 1)), '1 vaga');
    expect(makeupSpotsLabel(makeupOption('c4', 'x', spots: 2)), '2 vagas');
  });

  group('linha do crédito', () {
    test('de hoje até vencer, com as datas da turma', () {
      final stack = buildMakeupStack(makeupOptions);
      final track = buildMakeupTrack(
        makeupCredit,
        makeupClass: stack.first,
        picked: stack.first.lessons.first,
        today: makeupToday,
      );
      expect(track.daysLeft, 30);
      expect(track.daysLabel, '30 dias');
      expect(track.pin?.label, 'Sáb 2');
      expect(track.pin?.at, closeTo(5 / 30, 0.001));
      expect(track.dots.map((d) => d.isFull), [false, true, false, false]);
    });

    test('vence amanhã, hoje e já vencido', () {
      String label(String today) => buildMakeupTrack(
        makeupCredit,
        makeupClass: null,
        picked: null,
        today: today,
      ).daysLabel;
      expect(label('2027-01-26'), '1 dia');
      expect(label('2027-01-27'), 'vence hoje');
      expect(label('2027-01-29'), 'vence hoje');
    });

    test('no último dia nada sai da linha', () {
      final lesson = makeupOption('c3', '2027-01-27');
      final track = buildMakeupTrack(
        makeupCredit,
        makeupClass: buildMakeupStack([lesson]).single,
        picked: lesson,
        today: '2027-01-27',
      );
      expect(track.pin?.at, 0);
    });
  });

  group('botão', () {
    final suggested = suggestedMakeup(makeupOptions);
    final full = makeupLesson('c2-2026-12-29');

    test('com vaga: repor', () {
      final action = buildMakeupAction(suggested, suggested: suggested);
      expect(action.kind, MakeupActionKind.book);
      expect(action.label, 'Repor em Sáb 2 · 09:00');
      expect(action.hint, 'Vôlei Intermediário Sábado · Bruno');
      expect(action.busyLabel, 'Marcando Sáb 2 · 09:00');
    });

    test('sem o nome do professor, só a turma', () {
      final action = buildMakeupAction(
        makeupOption('c4', '2027-01-02', teacher: ''),
        suggested: null,
      );
      expect(action.hint, 'Vôlei Intermediário Sábado');
    });

    test('lotada: fila', () {
      final action = buildMakeupAction(full, suggested: suggested);
      expect(action.kind, MakeupActionKind.joinQueue);
      expect(action.label, 'Entrar na fila da turma');
      expect(action.hint, 'Ter 29 · 19:00 está lotada');
    });

    test('já na fila: outra aula, ou minhas aulas se não há', () {
      final other = buildMakeupAction(
        full,
        suggested: suggested,
        isWaiting: true,
      );
      expect(other.kind, MakeupActionKind.pickOther);
      expect(other.hint, 'Sáb 2 · 09:00 tem 2 vagas');
      final none = buildMakeupAction(full, suggested: null, isWaiting: true);
      expect(none.kind, MakeupActionKind.myClasses);
      expect(none.label, 'Ver minhas aulas');
    });
  });

  test('o erro só manda escolher outra quando o problema é a vaga', () {
    expect(
      makeupBookingError('A aula está sem vaga.'),
      'A aula está sem vaga. Escolha outra.',
    );
    expect(
      makeupBookingError('Este crédito já foi usado ou venceu.'),
      'Este crédito já foi usado ou venceu.',
    );
  });

  test('marcada: comprovante e a aula para mapa e calendário', () {
    final receipt = MakeupReceipt(
      credit: makeupCredit,
      lesson: makeupLesson('c4-2027-01-02'),
      remaining: const [makeupEarlierCredit],
    );
    expect(receipt.sourceLabel, 'Da aula de seg, 28 dez');
    expect(
      receipt.footnote,
      'Você ainda tem 1 crédito, até 15 jan. Se não puder ir, toque em '
      'Não vou em Minhas aulas e o crédito volta.',
    );
    expect(receipt.entry.kind, 'makeup');
    expect(receipt.entry.arenaName, 'Arena CFC');
    expect(receipt.entry.date, '2027-01-02');
  });

  test('marcada com mais de um crédito sobrando', () {
    final receipt = MakeupReceipt(
      credit: makeupCredit,
      lesson: makeupLesson('c4-2027-01-02'),
      remaining: const [makeupEarlierCredit, makeupEarlierCredit],
    );
    expect(
      receipt.footnote,
      startsWith('Você ainda tem 2 créditos, o primeiro até 15 jan. '),
    );
  });
}
