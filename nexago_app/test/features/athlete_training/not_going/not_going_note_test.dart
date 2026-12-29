import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/time/nexago_event_timezone.dart';
import 'package:nexago_app/features/athlete/domain/agenda/class_agenda_entry.dart';
import 'package:nexago_app/features/athlete_training/domain/athlete_training.dart';
import 'package:nexago_app/features/athlete_training/domain/class_presence.dart';
import 'package:nexago_app/features/athlete_training/domain/not_going_note.dart';

import '../../athlete/class_ticket/class_ticket_fixtures.dart';

/// A aula é segunda, 28/12/2026, 19:00, com 2 h de antecedência: o prazo do
/// crédito é 17:00 (20:00 UTC).
final _deadline = DateTime.utc(2026, 12, 28, 20);

TrainingSession _training([ClassAgendaEntry? entry]) =>
    trainingFromClass(entry ?? ticketEntry(), ticketBefore)!;

NotGoingNote _note({
  ClassAgendaEntry? entry,
  DateTime? now,
  String athlete = 'Bia Martins',
}) => buildNotGoingNote(
  _training(entry),
  now: now ?? ticketBefore,
  athleteName: athlete,
);

NotGoingNote _result(ClassRsvpResult outcome, {ClassAgendaEntry? entry}) =>
    buildNotGoingResult(_training(entry), outcome, athleteName: 'Bia Martins');

List<NotGoingActionKind> _kinds(NotGoingNote note) => [
  for (final a in note.actions) a.kind,
];

/// Tudo o que a folha mostra ou fala.
List<String> _texts(NotGoingNote note) => [
  note.title,
  note.subtitle,
  ?note.seal,
  note.phrase,
  ?note.strip?.title,
  ...?note.strip?.lines,
  for (final a in note.actions)
    ...[a.label, ?a.hint, a.busyLabel].where((_) => !note.isSent),
  ?note.announcement,
];

void main() {
  setUpAll(initializeNexagoEventTimezone);

  group('recado', () {
    test('diz de quem é, para quem vai e de que aula', () {
      final note = _note();
      expect(note.isSent, isFalse);
      expect(note.goesToTeacher, isTrue);
      expect(note.title, 'Para Bruno Lima');
      expect(note.subtitle, 'Aparece na chamada dele');
      expect(note.seal, 'O BRUNO VÊ');
      expect(note.phrase, 'Bia não vai à aula\nde seg 28, 19:00');
      expect(note.classLine, 'Vôlei Intermediário A · Arena CFC');
      expect(note.announcement, isNull);
    });

    test('sem o nome do atleta, fala com "você"', () {
      expect(_note(athlete: '  ').phrase, startsWith('Você não vai à aula\n'));
    });

    test('sem o nome do professor, "professor" no lugar', () {
      final entry = ticketEntry(teacherName: '');
      final note = _note(entry: entry, now: ticketCheckIn);
      expect(note.title, 'Para o professor');
      expect(note.seal, 'O PROFESSOR VÊ');
      expect(note.actions.single.hint, 'O professor fica sabendo agora');
      expect(
        note.strip?.lines.last,
        'O professor recebe o seu aviso do mesmo jeito',
      );

      final sent = _result(const ClassRsvpResult(credit: 'late'), entry: entry);
      expect(sent.subtitle, 'Está na chamada do professor');
      expect(sent.seal, 'Enviado ao professor');
    });

    test('sem o nome da arena, "na arena" e só a turma', () {
      final note = _note(entry: ticketEntry(arenaName: ''));
      expect(note.classLine, 'Vôlei Intermediário A');
      expect(note.strip?.lines.last, 'Vale em turmas do seu nível na arena');
    });
  });

  group('crédito antes de enviar', () {
    test('com antecedência: ganha, até quando e onde vale', () {
      final note = _note();
      expect(note.strip?.tone, NotGoingTone.promise);
      expect(note.strip?.mark, NotGoingMark.plusOne);
      expect(note.strip?.title, 'Você ganha 1 crédito de reposição');
      expect(note.strip?.lines, [
        'Avisando até 17:00 · faltam 1 h 48',
        'Vale em turmas do seu nível na Arena CFC',
      ]);
      expect(_kinds(note), [
        NotGoingActionKind.notify,
        NotGoingActionKind.notifyAndMakeup,
      ]);
      expect(note.actions.first.hint, 'Guarda o crédito');
      expect(note.actions.last.hint, 'E já escolhe outro horário');
    });

    test('em cima da hora: sem crédito e só "Só avisar"', () {
      final note = _note(now: ticketCheckIn);
      expect(note.strip?.tone, NotGoingTone.late);
      expect(note.strip?.mark, NotGoingMark.clock);
      expect(note.strip?.title, 'Sem crédito de reposição');
      expect(note.strip?.lines, [
        'O crédito valia para avisos até 17:00',
        'O Bruno recebe o seu aviso do mesmo jeito',
      ]);
      expect(_kinds(note), [NotGoingActionKind.notify]);
      expect(note.actions.single.hint, 'O Bruno fica sabendo agora');
    });

    test('exatamente no limite ainda ganha; 1 minuto depois, não', () {
      expect(_note(now: _deadline).strip?.tone, NotGoingTone.promise);
      expect(
        _note(now: _deadline).strip?.lines.first,
        'Avisando até 17:00 · último minuto',
      );
      final after = _deadline.add(const Duration(minutes: 1));
      expect(_note(now: after).strip?.tone, NotGoingTone.late);
      expect(_kinds(_note(now: after)), [NotGoingActionKind.notify]);
    });

    test('prazo em outro dia diz o dia', () {
      expect(
        _note(now: ticketTwoDaysBefore).strip?.lines.first,
        'Avisando até seg 28, 17:00 · faltam 2 dias',
      );
      expect(
        _note(now: DateTime.utc(2026, 12, 28, 1)).strip?.lines.first,
        'Avisando até amanhã, 17:00 · faltam 19 h',
      );
    });

    test('tempo que falta, do dia ao minuto', () {
      String left(Duration d) => notGoingTimeLeft(d);
      expect(left(const Duration(days: 1, hours: 3)), 'falta 1 dia');
      expect(left(const Duration(hours: 23, minutes: 5)), 'faltam 23 h 05');
      expect(left(const Duration(hours: 1)), 'falta 1 h');
      expect(left(const Duration(minutes: 59, seconds: 59)), 'faltam 59 min');
      expect(left(const Duration(minutes: 1)), 'falta 1 min');
      expect(left(const Duration(seconds: 20)), 'último minuto');
    });
  });

  group('encaixe: sair da aula, sem recado ao professor', () {
    test('reposição: o crédito volta, sem ganhar outro', () {
      final note = _note(entry: ticketEntry(kind: 'makeup'));
      expect(note.goesToTeacher, isFalse);
      expect(note.title, 'Sair desta reposição');
      expect(note.subtitle, 'Sua vaga é liberada');
      expect(note.seal, isNull);
      expect(note.phrase, 'Bia sai da reposição\nde seg 28, 19:00');
      expect(note.strip?.tone, NotGoingTone.promise);
      expect(note.strip?.mark, NotGoingMark.giveBack);
      expect(note.strip?.title, 'O crédito volta para você');
      expect(note.strip?.lines, [
        'Você sai desta reposição e o crédito volta para usar em outro horário.',
      ]);
      expect(_kinds(note), [NotGoingActionKind.notify]);
      expect(note.actions.single.label, 'Sair da reposição');
      expect(note.actions.single.hint, 'O crédito volta para você');
      expect(note.actions.single.busyLabel, 'Saindo');
    });

    test('experimental: a vaga é liberada, sem crédito', () {
      final note = _note(entry: ticketEntry(kind: 'trial'));
      expect(note.goesToTeacher, isFalse);
      expect(note.title, 'Sair desta aula experimental');
      expect(note.subtitle, 'Sua vaga é liberada');
      expect(note.seal, isNull);
      expect(note.phrase, 'Bia sai da aula experimental\nde seg 28, 19:00');
      expect(note.strip?.tone, NotGoingTone.neutral);
      expect(note.strip?.title, 'Você sai desta aula experimental');
      expect(note.strip?.lines, isEmpty);
      expect(_kinds(note), [NotGoingActionKind.notify]);
      expect(note.actions.single.label, 'Sair da aula');
      expect(note.actions.single.hint, 'Sua vaga é liberada');
    });

    test('sem o nome do atleta, fala com "você"', () {
      String phrase(String kind) => _note(
        entry: ticketEntry(kind: kind),
        athlete: '',
      ).phrase;
      expect(phrase('makeup'), 'Você sai da reposição\nde seg 28, 19:00');
      expect(
        phrase('trial'),
        'Você sai da aula experimental\nde seg 28, 19:00',
      );
    });

    test('o prazo do crédito não muda nada', () {
      for (final kind in ['makeup', 'trial']) {
        final entry = ticketEntry(kind: kind);
        final late = _note(entry: entry, now: ticketCheckIn);
        expect(late.strip?.title, _note(entry: entry).strip?.title);
        expect(_kinds(late), [NotGoingActionKind.notify]);
      }
    });

    test('nenhum texto fala do professor, antes ou depois', () {
      final spoken = RegExp('Bruno|professor|chamada|avis|envi');
      for (final kind in ['makeup', 'trial']) {
        final entry = ticketEntry(kind: kind);
        for (final credit in ['returned', 'late', 'granted', null]) {
          for (final note in [
            _note(entry: entry),
            _result(ClassRsvpResult(credit: credit), entry: entry),
          ]) {
            expect(_texts(note).where(spoken.hasMatch), isEmpty);
          }
        }
      }
    });
  });

  group('depois de enviar', () {
    test('ganhou: validade, onde vale e escolher horário', () {
      final note = _result(
        const ClassRsvpResult(
          credit: 'granted',
          creditId: 'cr1',
          expiresOn: '2027-01-27',
        ),
      );
      expect(note.isSent, isTrue);
      expect(note.title, 'Você avisou que não vai');
      expect(note.subtitle, 'Está na chamada do Bruno');
      expect(note.seal, 'Enviado ao Bruno');
      expect(note.strip?.tone, NotGoingTone.earned);
      expect(note.strip?.title, 'crédito de reposição');
      expect(note.strip?.lines, [
        'Vale até 27 jan',
        'Em turmas do seu nível na Arena CFC',
      ]);
      expect(_kinds(note), [
        NotGoingActionKind.close,
        NotGoingActionKind.pickMakeup,
      ]);
      expect(
        note.announcement,
        'Aviso enviado. Você ganhou 1 crédito de reposição. Vale até 27 jan.',
      );
    });

    test('ganhou sem validade nem id: não inventa e só fecha', () {
      final note = _result(const ClassRsvpResult(credit: 'granted'));
      expect(note.strip?.lines, ['Em turmas do seu nível na Arena CFC']);
      expect(_kinds(note), [NotGoingActionKind.close]);
    });

    test('em cima da hora', () {
      final note = _result(const ClassRsvpResult(credit: 'late'));
      expect(note.strip?.tone, NotGoingTone.late);
      expect(note.strip?.title, 'Em cima da hora não gera crédito');
      expect(note.strip?.lines, ['O seu aviso está na chamada do Bruno']);
      expect(_kinds(note), [NotGoingActionKind.close]);
    });

    test('limite do plano: neutro, sem tom de erro', () {
      final note = _result(const ClassRsvpResult(credit: 'limit'));
      expect(note.strip?.tone, NotGoingTone.neutral);
      expect(note.strip?.title, 'Sem crédito desta vez');
      expect(note.strip?.lines, ['Seu plano já usou as reposições deste mês']);
      expect(_kinds(note), [NotGoingActionKind.close]);
    });

    test('reposição desmarcada: o crédito voltou e ele saiu da lista', () {
      final note = _result(
        const ClassRsvpResult(credit: 'returned'),
        entry: ticketEntry(kind: 'makeup'),
      );
      expect(note.title, 'Reposição desmarcada');
      expect(note.goesToTeacher, isFalse);
      expect(note.subtitle, 'Você saiu da lista desta aula');
      expect(note.seal, 'Desmarcada');
      expect(note.strip?.tone, NotGoingTone.earned);
      expect(note.strip?.mark, NotGoingMark.giveBack);
      expect(note.strip?.title, 'O crédito voltou para você');
      expect(note.strip?.lines, ['Use em outro horário']);
      expect(
        note.announcement,
        'Reposição desmarcada. O crédito voltou para você.',
      );
    });

    test('reposição sem crédito de volta: não inventa', () {
      final note = _result(
        const ClassRsvpResult(credit: null),
        entry: ticketEntry(kind: 'makeup'),
      );
      expect(note.strip, isNull);
      expect(note.announcement, 'Reposição desmarcada.');
    });

    test('experimental desmarcada: sem faixa e sem falar da chamada', () {
      final note = _result(
        const ClassRsvpResult(credit: null),
        entry: ticketEntry(kind: 'trial'),
      );
      expect(note.strip, isNull);
      expect(note.title, 'Aula experimental desmarcada');
      expect(note.subtitle, 'Você saiu da lista desta aula');
      expect(note.seal, 'Desmarcada');
      expect(note.announcement, 'Aula experimental desmarcada.');
    });

    test('arena sem crédito (ou resposta desconhecida): só o professor', () {
      for (final credit in ['disabled', null, 'novidade']) {
        final note = _result(ClassRsvpResult(credit: credit));
        expect(note.strip, isNull, reason: '$credit');
        expect(note.subtitle, 'Está na chamada do Bruno');
        expect(note.announcement, 'Aviso enviado ao professor.');
        expect(_kinds(note), [NotGoingActionKind.close]);
      }
    });
  });
}
