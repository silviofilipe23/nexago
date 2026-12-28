import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/athlete/domain/agenda/class_agenda_entry.dart';
import 'package:nexago_app/features/athlete/domain/agenda/class_ticket_logic.dart';
import 'package:nexago_app/features/athlete_training/domain/class_presence.dart';
import 'package:nexago_app/features/athlete_training/domain/class_review.dart';
import 'package:nexago_app/features/professor_mode/domain/professor_lesson_plans.dart';

import 'class_ticket_fixtures.dart';

ClassTicket _ticket(
  ClassAgendaEntry entry,
  DateTime now, {
  LessonPlanView? plan,
  List<ClassMakeupCredit> credits = const [],
  List<ClassReview>? reviews = const [],
}) => buildClassTicket(
  entry,
  now: now,
  plan: plan,
  credits: credits,
  reviews: reviews,
);

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  group('antes da aula', () {
    test('sem resposta: pergunta, com o prazo do crédito', () {
      final ticket = _ticket(ticketEntry(), ticketBefore, plan: ticketPlan());

      expect(ticket.band, 'AGENDADA');
      expect(ticket.tone, ClassTicketTone.waiting);
      expect(ticket.dateLabel, 'SEG · 28 DEZ');
      expect(ticket.typeLabel, 'Turma');
      expect(ticket.attendance, 'Chamada ainda não feita');
      final stub = ticket.stub as TicketStubAsk;
      expect(stub.hint.lead, 'Não vai? Avise até 17:00 e ganhe');
      expect(stub.hint.strong, '1 crédito de reposição');
      expect(stub.hint.isCredit, isTrue);
      expect(ticket.showsShortcuts, isTrue);
      expect(ticket.showsStory, isFalse);
      expect(ticket.reviewKey, isNull);
      expect(ticket.stamped, isFalse);
    });

    test('dias antes, o prazo diz o dia', () {
      final ask =
          _ticket(ticketEntry(), ticketTwoDaysBefore).stub as TicketStubAsk;
      expect(ask.hint.lead, 'Não vai? Avise até seg 28 às 17:00 e ganhe');

      final going =
          _ticket(ticketEntry(rsvp: 'going'), ticketTwoDaysBefore).stub
              as TicketStubGoing;
      expect(going.checkInOpens, 'Check-in abre seg 28 às 18:00');
    });

    test('véspera: "amanhã"', () {
      final eve = ticketBefore.subtract(const Duration(days: 1));
      final going =
          _ticket(ticketEntry(rsvp: 'going'), eve).stub as TicketStubGoing;
      expect(going.checkInOpens, 'Check-in abre amanhã às 18:00');
    });

    test('em cima da hora não promete crédito', () {
      final stub =
          _ticket(ticketEntry(), ticketLateNotice).stub as TicketStubAsk;
      expect(stub.hint.isCredit, isFalse);
      expect(stub.hint.strong, 'Em cima da hora não gera crédito');
    });

    test('"Vou": confirmada e a hora do check-in', () {
      final ticket = _ticket(ticketEntry(rsvp: 'going'), ticketBefore);

      expect(ticket.band, 'CONFIRMADA');
      expect(ticket.tone, ClassTicketTone.confirmed);
      final stub = ticket.stub as TicketStubGoing;
      expect(stub.checkInOpens, 'Check-in abre às 18:00');
      expect(stub.hint.lead, 'Não vai mais? Avise até 17:00 e ganhe');
    });

    test('"Não vou" com crédito: dá para escolher o horário e voltar', () {
      // Avisou a tempo: o servidor já marca a falta justificada.
      final ticket = _ticket(
        ticketEntry(rsvp: 'not_going', mark: 'excused'),
        ticketBefore,
        credits: const [ticketCredit],
      );

      expect(ticket.band, 'AVISOU QUE NÃO VAI');
      expect(ticket.tone, ClassTicketTone.away);
      final stub = ticket.stub as TicketStubAway;
      expect(stub.title, 'Você avisou que não vai');
      expect(stub.note, '+1 crédito de reposição');
      expect(stub.creditId, 'cr1');
      expect(stub.canReturn, isTrue);
    });

    test('"Não vou" em cima da hora: sem crédito, e o motivo', () {
      final stub =
          _ticket(ticketEntry(rsvp: 'not_going'), ticketLateNotice).stub
              as TicketStubAway;
      expect(stub.note, 'Em cima da hora não gera crédito');
      expect(stub.isLate, isTrue);
      expect(stub.creditId, isNull);
      expect(stub.canReturn, isTrue);
    });

    test('"Não vou" a tempo sem crédito (plano no limite, arena sem '
        'reposição): não culpa a hora', () {
      final stub =
          _ticket(
                ticketEntry(rsvp: 'not_going', mark: 'excused'),
                ticketBefore,
              ).stub
              as TicketStubAway;
      expect(stub.note, 'O professor foi avisado');
      expect(stub.creditId, isNull);
    });

    test('crédito de outra aula não conta', () {
      const other = ClassMakeupCredit(
        creditId: 'cr2',
        arenaId: 'a1',
        arenaName: 'Arena CFC',
        classId: 'c1',
        className: 'Vôlei Intermediário A',
        level: '',
        sourceDate: '2026-12-21',
        expiresOn: '2027-01-20',
      );
      final stub =
          _ticket(
                ticketEntry(rsvp: 'not_going', mark: 'excused'),
                ticketBefore,
                credits: const [other],
              ).stub
              as TicketStubAway;
      expect(stub.creditId, isNull);
    });
  });

  group('check-in', () {
    test('aberto, quem vai: minutos e a presença confirmada', () {
      final ticket = _ticket(ticketEntry(rsvp: 'going'), ticketCheckIn);

      expect(ticket.band, 'CHECK-IN ABERTO');
      expect(ticket.tone, ClassTicketTone.checkIn);
      final stub = ticket.stub as TicketStubCheckIn;
      expect(stub.title, 'Aula começa em 36 min');
      expect(stub.note, 'Presença confirmada');
      expect(stub.isConfirmed, isTrue);
      expect(stub.canDecline, isTrue);
      expect(ticket.showsShortcuts, isTrue);
    });

    test('aberto, sem resposta: até quando dá para fazer', () {
      final stub =
          _ticket(ticketEntry(), ticketCheckIn).stub as TicketStubCheckIn;
      expect(stub.note, 'Check-in até 20:30');
      expect(stub.isConfirmed, isFalse);
      expect(stub.canDecline, isTrue);
    });

    test('aberto ganha do "Não vou" já avisado', () {
      final ticket = _ticket(
        ticketEntry(rsvp: 'not_going', mark: 'excused'),
        ticketCheckIn,
        credits: const [ticketCredit],
      );
      expect(ticket.band, 'CHECK-IN ABERTO');
      final stub = ticket.stub as TicketStubCheckIn;
      expect(stub.note, 'Você avisou que não vai');
      expect(stub.canDecline, isFalse);
    });

    test('depois de começar segue aberto, sem "Não vou"', () {
      final stub =
          _ticket(ticketEntry(rsvp: 'going'), ticketOngoing).stub
              as TicketStubCheckIn;
      expect(stub.title, 'Aula começou às 19:00');
      expect(stub.canDecline, isFalse);
    });

    test('feito: o servidor já marca presente', () {
      final ticket = _ticket(
        ticketEntry(rsvp: 'going', checkedIn: true, mark: 'present'),
        ticketCheckIn,
      );
      expect(ticket.band, 'CHECK-IN FEITO');
      expect(ticket.tone, ClassTicketTone.confirmed);
      expect(ticket.stamped, isTrue);
      expect(ticket.attendance, 'Presença confirmada na chamada');
      final stub = ticket.stub as TicketStubInfo;
      expect(stub.title, 'Check-in feito');
      expect(stub.note, 'Aula começa em 36 min');
      expect(ticket.showsStory, isFalse);
      expect(ticket.reviewKey, isNull);
    });
  });

  group('depois da aula', () {
    test('presente: números, carimbo, avaliação e story', () {
      final ticket = _ticket(
        ticketEntry(
          rsvp: 'going',
          checkedIn: true,
          mark: 'present',
          status: 'completed',
        ),
        ticketAfter,
      );
      expect(ticket.band, 'CHECK-IN FEITO');
      expect(ticket.stub, isA<TicketStubNumbers>());
      expect(ticket.stamped, isTrue);
      expect(ticket.showsStory, isTrue);
      expect(ticket.reviewKey, 'a_s-2812');
      expect(ticket.showsShortcuts, isFalse);
    });

    test('presente sem check-in pelo app', () {
      final ticket = _ticket(
        ticketEntry(mark: 'present', status: 'completed'),
        ticketAfter,
      );
      expect(ticket.band, 'AULA CONCLUÍDA');
      expect(ticket.tone, ClassTicketTone.confirmed);
    });

    test('avaliação: só carregada, pendente e dentro de 7 dias', () {
      final entry = ticketEntry(mark: 'present', status: 'completed');
      expect(_ticket(entry, ticketAfter, reviews: null).reviewKey, isNull);
      expect(
        _ticket(entry, ticketAfter, reviews: [ticketReview]).reviewKey,
        isNull,
      );
      expect(
        _ticket(entry, ticketAfter.add(const Duration(days: 8))).reviewKey,
        isNull,
      );
    });

    test('sem chamada: números e story, sem avaliar nem carimbo', () {
      final ticket = _ticket(ticketEntry(rsvp: 'going'), ticketAfter);
      expect(ticket.band, 'REALIZADA');
      expect(ticket.tone, ClassTicketTone.neutral);
      expect(ticket.stub, isA<TicketStubNumbers>());
      expect(ticket.attendance, 'Chamada ainda não feita');
      expect(ticket.stamped, isFalse);
      expect(ticket.showsStory, isTrue);
      expect(ticket.reviewKey, isNull);
    });

    test('falta: sem números, story nem avaliação', () {
      final ticket = _ticket(
        ticketEntry(mark: 'absent', status: 'completed'),
        ticketAfter,
      );
      expect(ticket.band, 'FALTA');
      expect(ticket.tone, ClassTicketTone.away);
      expect((ticket.stub as TicketStubInfo).title, 'Falta na chamada');
      expect(ticket.attendance, isNull, reason: 'o canhoto já diz');
      expect(ticket.showsStory, isFalse);
      expect(ticket.reviewKey, isNull);
    });

    test('falta depois do check-in: vale a chamada', () {
      final ticket = _ticket(
        ticketEntry(mark: 'absent', checkedIn: true, status: 'completed'),
        ticketAfter,
      );
      expect(ticket.band, 'FALTA');
      expect(ticket.stamped, isFalse);
      expect(ticket.stub, isA<TicketStubInfo>());
    });

    test('justificada: o crédito que sobrou ainda leva à reposição', () {
      final entry = ticketEntry(
        rsvp: 'not_going',
        mark: 'excused',
        status: 'completed',
      );
      final ticket = _ticket(entry, ticketAfter, credits: const [ticketCredit]);
      expect(ticket.band, 'FALTA AVISADA');
      final stub = ticket.stub as TicketStubAway;
      expect(stub.title, 'Falta justificada');
      expect(stub.creditId, 'cr1');
      expect(stub.canReturn, isFalse);
      expect(ticket.showsStory, isFalse);

      final used = _ticket(entry, ticketAfter).stub as TicketStubInfo;
      expect(used.title, 'Falta justificada');
    });
  });

  group('cancelada, professor e tipos', () {
    test('cancelada: nada além do que era', () {
      final ticket = _ticket(
        ticketEntry(status: 'canceled', rsvp: 'going'),
        ticketCheckIn,
        plan: ticketPlan(feedback: true),
      );
      expect(ticket.band, 'CANCELADA');
      expect(ticket.tone, ClassTicketTone.canceled);
      expect(ticket.isCanceled, isTrue);
      final stub = ticket.stub as TicketStubCanceled;
      expect(stub.title, 'Aula cancelada pela arena');
      expect(ticket.attendance, isNull);
      expect(ticket.back, isNull);
      expect(ticket.showsShortcuts, isFalse);
      expect(ticket.showsStory, isFalse);
      expect(ticket.reviewKey, isNull);
    });

    test('professor: sem ação de aluno', () {
      for (final now in [ticketBefore, ticketCheckIn, ticketAfter]) {
        final ticket = _ticket(
          ticketEntry(role: 'teacher'),
          now,
          plan: ticketPlan(),
        );
        expect(ticket.band, 'VOCÊ DÁ AULA');
        expect(ticket.stub, isA<TicketStubInfo>());
        expect(ticket.back, isNull);
        expect(ticket.showsShortcuts, isFalse);
        expect(ticket.showsStory, isFalse);
        expect(ticket.reviewKey, isNull);
      }
    });

    test('reposição: o rótulo e o crédito que volta', () {
      final ticket = _ticket(ticketEntry(kind: 'makeup'), ticketBefore);
      expect(ticket.typeLabel, 'Reposição');
      final stub = ticket.stub as TicketStubAsk;
      expect(stub.hint.lead, 'Não vai? Avise e o crédito volta');
      expect(stub.hint.strong, 'para usar em outro horário');
    });

    test('experimental: o rótulo, sem falar de crédito', () {
      final ticket = _ticket(ticketEntry(kind: 'trial'), ticketBefore);
      expect(ticket.typeLabel, 'Experimental');
      final stub = ticket.stub as TicketStubAsk;
      expect(stub.hint.lead, 'Não vai? Avise o professor');
      expect(stub.hint.strong, isNull);
    });

    test('data que não dá para ler não quebra', () {
      final ticket = _ticket(ticketEntry(date: ''), ticketBefore);
      expect(ticket.stub, isA<TicketStubInfo>());
      expect(ticket.showsShortcuts, isFalse);
    });
  });

  group('verso', () {
    test('sem plano publicado ou com o plano oculto: não vira', () {
      expect(_ticket(ticketEntry(), ticketBefore).back, isNull);
      expect(
        _ticket(
          ticketEntry(),
          ticketBefore,
          plan: ticketPlan(visible: false),
        ).back,
        isNull,
      );
    });

    test('plano: o foco do aluno na espia', () {
      final back = _ticket(
        ticketEntry(),
        ticketBefore,
        plan: ticketPlan(),
      ).back!;
      expect(back.cornerLabel, 'VER PLANO');
      expect(back.peekLabel, 'SEU FOCO');
      expect(back.peekText, ticketFocus);
      expect(back.showsPlan, isTrue);
      expect(back.openLabel, 'Ver plano da aula');
    });

    test('plano sem foco: o objetivo', () {
      final back = _ticket(
        ticketEntry(),
        ticketBefore,
        plan: ticketPlan(focus: null),
      ).back!;
      expect(back.peekLabel, 'PLANO DA AULA');
      expect(back.peekText, startsWith('Sacar com direção'));
    });

    test('feedback: há quanto tempo e a tarefa', () {
      final entry = ticketEntry(mark: 'present', status: 'completed');
      final back = _ticket(
        entry,
        ticketAfter,
        plan: ticketPlan(feedback: true),
      ).back!;
      expect(back.cornerLabel, 'VER FEEDBACK');
      expect(back.peekLabel, 'FEEDBACK · HÁ 20 MIN');
      expect(back.peekText, 'Veja o feedback de Bruno e a tarefa para casa');
      expect(back.openLabel, 'Ver plano da aula');

      final noTask = _ticket(
        entry,
        ticketAfter,
        plan: ticketPlan(feedback: true, homework: null),
      ).back!;
      expect(noTask.peekText, 'Veja o feedback de Bruno');
    });

    test('só o feedback, com o plano oculto: vira e abre o feedback', () {
      final back = _ticket(
        ticketEntry(mark: 'present', status: 'completed'),
        ticketAfter,
        plan: ticketPlan(feedback: true, visible: false),
      ).back!;
      expect(back.showsPlan, isFalse);
      expect(back.openLabel, 'Ver feedback da aula');
    });
  });

  test('o bilhete é lido numa frase', () {
    expect(
      _ticket(ticketEntry(), ticketBefore).spoken,
      'Ingresso da aula. AGENDADA. Vôlei Intermediário A, Turma, '
      'segunda-feira, 28 de dezembro, 19:00 às 20:30, Arena CFC, Quadra 2, '
      'professor Bruno Lima',
    );
  });
}
