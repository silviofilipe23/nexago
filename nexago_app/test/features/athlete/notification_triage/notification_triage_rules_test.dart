import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/notifications/notification_navigation.dart';
import 'package:nexago_app/features/athlete/domain/notification_triage/notification_triage_rules.dart';

import 'notification_triage_test_support.dart';

const _ids = {
  'inviteId': 'i1',
  'tournamentId': 't1',
  'registrationId': 'r1',
  'bookingId': 'b1',
  'arenaId': 'a1',
  'linkId': 'l1',
  'url': '/torneios/t1',
};

TriageAnswerKind? _answerOf(String type, [Map<String, String> data = _ids]) =>
    triageAnswerKind(triageNotification('n', type: type, data: data));

void main() {
  group('ação de resolver x ação de consulta', () {
    test('ação que resolve algo pede resposta', () {
      for (final label in [
        'Aceitar',
        'Recusar',
        'Pagar',
        'Pagar agora',
        'Ir para pagamento',
        'Lançar placar',
        'Marcar placar',
        'Conferir e enviar',
        'Ler e assinar',
        'Analisar',
        'Abrir chamada',
        'Inscrever-se',
        'Avaliar',
        'Ver convite',
      ]) {
        expect(isAnswerActionLabel(label), isTrue, reason: label);
      }
    });

    test('ação de só olhar ou de oportunidade não pede resposta', () {
      for (final label in [
        'Ver',
        'Ver detalhes',
        'Ver torneio',
        'Ver inscrição',
        'Ver pagamento',
        'Ver avaliação',
        'Ver conversa',
        'Ver comunicado',
        'Postar no story',
        'Entrar',
      ]) {
        expect(isAnswerActionLabel(label), isFalse, reason: label);
      }
    });
  });

  test('só o que é de consulta deixa de ser botão nas novidades', () {
    for (final label in ['Ver', 'Ver torneio', 'Ver inscrição']) {
      expect(isViewOnlyActionLabel(label), isTrue, reason: label);
    }
    for (final label in ['Ver convite', 'Entrar', 'Pagar', '']) {
      expect(isViewOnlyActionLabel(label), isFalse, reason: label);
    }
  });

  group('triageAnswerKind', () {
    test('convites', () {
      expect(_answerOf('tournament_partner_invite'), TriageAnswerKind.invite);
      expect(_answerOf('booking_invite'), TriageAnswerKind.invite);
      expect(_answerOf('professor_link_invite'), TriageAnswerKind.invite);
    });

    test('pagamentos', () {
      expect(
        _answerOf('tournament_payment_reminder'),
        TriageAnswerKind.payment,
      );
      expect(
        _answerOf('tournament_partner_invite_accepted'),
        TriageAnswerKind.payment,
      );
      expect(
        _answerOf(schedulePlanChargeLinkNotificationType),
        TriageAnswerKind.payment,
      );
    });

    test('placares', () {
      for (final type in [
        'pelada_score_prompt',
        'pelada_score_suggested',
        'pelada_score_keeper',
      ]) {
        expect(_answerOf(type), TriageAnswerKind.score, reason: type);
      }
    });

    test('contrato e pedido a analisar são genéricos', () {
      expect(_answerOf('arena_professor_request'), TriageAnswerKind.other);
      expect(
        _answerOf(centerContractNotificationType, const {
          'centerId': 'c1',
          'contractId': 'k1',
        }),
        TriageAnswerKind.other,
      );
    });

    test('consulta, sem botão e desconhecida não esperam resposta', () {
      for (final type in [
        'arena_booking_created',
        'arena_booking_1h_reminder',
        'match_reminder',
        'slot_vacancy_available',
        'tournament_registration_confirmed',
        'tournament_communication',
        'ranking_up',
        'ranking_story_share',
        'achievement',
        'tipo_que_nao_existe',
      ]) {
        expect(_answerOf(type), isNull, reason: type);
      }
    });

    test('convite já respondido não espera resposta', () {
      expect(
        triageAnswerKind(partnerInvite('a', response: 'accepted')),
        isNull,
      );
      expect(
        triageAnswerKind(partnerInvite('a', response: 'declined')),
        isNull,
      );
    });

    test('botão que não leva a lugar nenhum não vira cartão', () {
      expect(_answerOf('tournament_payment_reminder', const {}), isNull);
    });
  });

  group('isAwaitingAnswer', () {
    test('não lida, não dispensada e com até 7 dias', () {
      const week = Duration(days: 7);

      expect(isAwaitingAnswer(partnerInvite('a'), triageNow), isTrue);
      expect(
        isAwaitingAnswer(partnerInvite('a', ago: week), triageNow),
        isTrue,
      );
      expect(
        isAwaitingAnswer(
          partnerInvite('a', ago: week + const Duration(minutes: 1)),
          triageNow,
        ),
        isFalse,
      );
      expect(
        isAwaitingAnswer(partnerInvite('a', read: true), triageNow),
        isFalse,
      );
      expect(
        isAwaitingAnswer(
          triageNotification(
            'a',
            type: 'booking_invite',
            data: _ids,
            dismissed: true,
          ),
          triageNow,
        ),
        isFalse,
      );
    });
  });

  group('triageBookingStart', () {
    test('lê data e hora na parede de São Paulo', () {
      expect(
        triageBookingStart(bookingReminder('a')),
        DateTime.utc(2027, 1, 16, 22),
      );
    });

    test('aceita segundos e espaços, como o servidor', () {
      expect(
        triageBookingStart(
          bookingReminder('a', date: ' 2027-01-16 ', startTime: ' 19:00:00 '),
        ),
        DateTime.utc(2027, 1, 16, 22),
      );
    });

    test('formato inválido não vira horário', () {
      for (final (date, time) in [
        ('', '19:00'),
        ('2027-01-16', ''),
        ('16/01/2027', '19:00'),
        ('2027-02-31', '19:00'),
        ('2027-13-01', '19:00'),
        ('2027-01-16', '7pm'),
        ('2027-01-16', '9:00'),
        ('2027-01-16', '24:00'),
        ('2027-01-16', '19:75'),
      ]) {
        expect(
          triageBookingStart(bookingReminder('a', date: date, startTime: time)),
          isNull,
          reason: '$date $time',
        );
      }
    });

    test('só lembrete de reserva tem horário no dado', () {
      expect(
        triageBookingStart(
          triageNotification(
            'a',
            type: 'match_reminder',
            data: const {'date': '2027-01-16', 'startTime': '19:00'},
          ),
        ),
        isNull,
      );
    });
  });

  group('isOnTheClock', () {
    test('lembrete de reserva vale até a hora do jogo', () {
      final start = DateTime.utc(2027, 1, 16, 22);

      expect(isOnTheClock(bookingReminder('a'), triageNow), isTrue);
      expect(
        isOnTheClock(
          bookingReminder('a'),
          start.subtract(const Duration(seconds: 1)),
        ),
        isTrue,
      );
      expect(isOnTheClock(bookingReminder('a'), start), isFalse);
    });

    test('lida ou dispensada sai do relógio', () {
      expect(
        isOnTheClock(bookingReminder('a', read: true), triageNow),
        isFalse,
      );
      expect(
        isOnTheClock(bookingReminder('a', dismissed: true), triageNow),
        isFalse,
      );
    });

    test('sem horário legível vale só a antecedência do lembrete', () {
      const quarter = 'arena_booking_15m_reminder';

      expect(
        isOnTheClock(
          bookingReminder('a', startTime: '', ago: const Duration(minutes: 59)),
          triageNow,
        ),
        isTrue,
      );
      expect(
        isOnTheClock(
          bookingReminder('a', startTime: '', ago: const Duration(minutes: 60)),
          triageNow,
        ),
        isFalse,
      );
      expect(
        isOnTheClock(
          bookingReminder(
            'a',
            type: quarter,
            startTime: '',
            ago: const Duration(minutes: 16),
          ),
          triageNow,
        ),
        isFalse,
      );
    });

    test('lembrete de partida vale por 2 horas', () {
      expect(
        isOnTheClock(
          triageNotification(
            'a',
            type: 'match_reminder',
            ago: const Duration(minutes: 119),
          ),
          triageNow,
        ),
        isTrue,
      );
      expect(
        isOnTheClock(
          triageNotification(
            'a',
            type: 'match_reminder',
            ago: const Duration(hours: 2),
          ),
          triageNow,
        ),
        isFalse,
      );
    });

    test('outros tipos nunca entram pelo relógio', () {
      expect(isOnTheClock(partnerInvite('a'), triageNow), isFalse);
    });
  });
}
