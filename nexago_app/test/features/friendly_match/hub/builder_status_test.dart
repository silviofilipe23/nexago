import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/friendly_match/domain/friendly_match_models.dart';
import 'package:nexago_app/features/friendly_match/domain/hub/invite_ticket_view.dart';

import 'builder_test_support.dart';
import 'hub_scenario.dart';

const _invited = FriendlySlotStatus.invited;
const _accepted = FriendlySlotStatus.accepted;
const _declined = FriendlySlotStatus.declined;
const _expired = FriendlySlotStatus.expired;
const _countered = FriendlySlotStatus.countered;

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  void expectStatus(
    InviteTicketView ticket,
    String label,
    InviteTicketStatusIcon icon,
    InviteTicketTone tone,
  ) {
    expect(ticket.statusLabel, label);
    expect(ticket.statusIcon, icon);
    expect(ticket.tone, tone);
  }

  group('prazo para responder', () {
    InviteTicketView due(DateTime? expiresAt, {DateTime? now}) =>
        ticketOf(caioCalls(expiresAt: expiresAt), now: now);

    test('sem prazo, aguarda a sua resposta', () {
      final ticket = due(null);

      expectStatus(ticket, 'Aguardando sua resposta',
          InviteTicketStatusIcon.clock, InviteTicketTone.neutral);
      expect(ticket.urgency, isNull);
      expect(ticket.canRespond, isTrue);
    });

    test('de 2 a 6 dias à frente diz o dia da semana', () {
      expect(due(DateTime(2026, 12, 29, 19, 30)).statusLabel,
          'Responda até ter, 19:30');
      expect(due(DateTime(2027, 1, 1, 19, 30)).statusLabel,
          'Responda até sex, 19:30');
    });

    test('a partir de 7 dias diz a data', () {
      expect(due(DateTime(2027, 1, 12, 19, 30)).statusLabel,
          'Responda até 12 jan, 19:30');
    });

    test('menos de uma hora conta em minutos', () {
      final ticket = due(DateTime(2026, 12, 26, 15, 25));

      expect(ticket.tone, InviteTicketTone.urgent);
      expect(ticket.urgency, 'restam 45 min');
    });

    test('exatamente 6 horas ainda é urgente', () {
      final ticket = due(DateTime(2026, 12, 26, 20, 40));

      expect(ticket.tone, InviteTicketTone.urgent);
      expect(ticket.urgency, 'restam 6h');
    });

    test('um pouco mais de 6 horas não tem pressa', () {
      final ticket = due(DateTime(2026, 12, 26, 20, 41));

      expect(ticket.statusLabel, 'Responda até 20:41');
      expect(ticket.tone, InviteTicketTone.neutral);
      expect(ticket.urgency, isNull);
    });

    test('os minutos levam zero à esquerda depois da hora', () {
      expect(due(DateTime(2026, 12, 26, 16, 45)).urgency, 'restam 2h05');
    });

    test('uma hora e um minuto vão no singular', () {
      expect(due(DateTime(2026, 12, 26, 15, 40)).urgency, 'resta 1h');
      expect(due(DateTime(2026, 12, 26, 14, 41)).urgency, 'resta 1 min');
      expect(due(DateTime(2026, 12, 26, 14, 40, 20)).urgency, 'resta 1 min');
    });

    test('prazo de amanhã ainda pode ser urgente', () {
      final ticket = due(
        DateTime(2026, 12, 27, 1),
        now: DateTime(2026, 12, 26, 22, 30),
      );

      expect(ticket.statusLabel, 'Responda até amanhã, 01:00');
      expect(ticket.urgency, 'restam 2h30');
    });

    test('prazo vencido vira convite expirado, sem conta negativa', () {
      final ticket = due(DateTime(2026, 12, 26, 14, 37));

      expectStatus(ticket, 'Convite expirado', InviteTicketStatusIcon.clock,
          InviteTicketTone.muted);
      expect(ticket.urgency, isNull);
      expect(ticket.sideNote, isNull);
      expect(ticket.canRespond, isFalse);
      expect(ticket.accepted, isNull);
      expect(ticket.isPending, isFalse);
    });

    test('no instante exato do prazo não mostra contagem', () {
      final ticket = due(scenarioNow);

      expect(ticket.statusLabel, 'Aguardando sua resposta');
      expect(ticket.tone, InviteTicketTone.neutral);
      expect(ticket.urgency, isNull);
    });
  });

  group('contraproposta', () {
    test('convidado que contrapropôs aguarda quem chamou', () {
      final match = matchWith(
        [viewerSlot(_countered, counter: counterBy(viewerUid), score: 88)],
        organizer: 'Caio',
      );

      final ticket = ticketOf(match, group: InviteHubGroup.sent);

      expectStatus(ticket, 'Aguardando Caio', InviteTicketStatusIcon.hourglass,
          InviteTicketTone.waiting);
      expect(ticket.sideNote, 'contraproposta');
      expect(ticket.dayLabel, 'Quarta');
      expect(ticket.timeLabel, '10:00');
      expect(ticket.title, 'Caio');
      expect(ticket.canRespond, isFalse);
      expect(ticket.alternative, isNull);
    });

    test('organizador responde a contraproposta', () {
      final match = matchWith([
        person('Caio', _countered,
            counter: counterBy(
              'caio',
              location: const FriendlyMatchLocation(freeText: 'Praia do Lago'),
            )),
      ]);

      final ticket = ticketOf(match);

      expectStatus(ticket, 'Aguardando sua resposta',
          InviteTicketStatusIcon.clock, InviteTicketTone.neutral);
      expect(ticket.sideNote, 'contraproposta');
      expect(ticket.canRespond, isTrue);
      expect(ticket.dateLabel, 'qua, 30 dez');
      expect(ticket.placeLabel, 'Praia do Lago');
    });

    test('sem local novo, vale o do convite', () {
      final match = matchWith(
        [person('Caio', _countered, counter: counterBy('caio'))],
      );

      expect(ticketOf(match).placeLabel, 'Areia Norte');
    });

    test('com prazo curto, o prazo toma o lugar da nota', () {
      final match = matchWith([
        person('Caio', _countered,
            counter: counterBy('caio'), expiresAt: DateTime(2026, 12, 26, 17)),
      ]);

      final ticket = ticketOf(match);

      expect(ticket.urgency, 'restam 2h20');
      expect(ticket.sideNote, isNull);
    });
  });

  group('esperando os convidados', () {
    test('duas pessoas pelo nome, três ou mais pela conta', () {
      final two = matchWith([
        person('Nanda', _accepted),
        person('Rafa', _invited),
        person('Bia', _invited),
      ]);
      final three = matchWith([
        person('Caio', _invited),
        person('Rafa', _invited),
        person('Bia', _invited),
      ]);

      final twoTicket = ticketOf(two, group: InviteHubGroup.sent);

      expectStatus(twoTicket, 'Aguardando Rafa e Bia',
          InviteTicketStatusIcon.hourglass, InviteTicketTone.waiting);
      expect(twoTicket.sideNote, '1/3 confirmados');
      expect(ticketOf(three, group: InviteHubGroup.sent).statusLabel,
          'Aguardando 3 pessoas');
    });

    test('quem já aceitou aguarda os outros', () {
      final match = matchWith([
        person('Léo', _accepted),
        viewerSlot(_accepted),
        person('Nanda', _invited),
      ], organizer: 'Duda');

      final ticket = ticketOf(match, group: InviteHubGroup.sent);

      expect(ticket.statusLabel, 'Aguardando Nanda');
      expect(ticket.sideNote, '2/3 confirmados');
    });

    test('sem ninguém para responder, aguarda quem repõe a vaga', () {
      final match = matchWith([
        viewerSlot(_accepted),
        person('Nanda', _declined),
      ], organizer: 'Duda');

      expect(ticketOf(match, group: InviteHubGroup.sent).statusLabel,
          'Aguardando Duda');
    });

    test('grupo já completo e ainda sem confirmar não inventa espera', () {
      final match = matchWith([person('Nanda', _accepted)]);

      expect(ticketOf(match, group: InviteHubGroup.sent).statusLabel,
          'Aguardando resposta');
    });
  });

  group('vaga aberta', () {
    test('vencida: a pessoa não respondeu', () {
      final persisted = matchWith([
        person('Nanda', _accepted),
        person('Bia', _expired),
      ]);
      final onClient = matchWith([
        person('Nanda', _accepted),
        person('Bia', _invited, expiresAt: DateTime(2026, 12, 26, 14)),
      ]);

      for (final match in [persisted, onClient]) {
        final ticket = ticketOf(match, group: InviteHubGroup.sent);

        expectStatus(ticket, 'Bia não respondeu',
            InviteTicketStatusIcon.declined, InviteTicketTone.declined);
        expect(ticket.sideNote, '1/2 confirmados');
      }
    });

    test('mais de uma: conta as vagas', () {
      final match = matchWith([
        person('Nanda', _accepted),
        person('Bia', _declined),
        person('Rafa', _expired),
      ]);

      expect(ticketOf(match, group: InviteHubGroup.sent).statusLabel,
          '2 vagas abertas');
    });

    test('no 1:1 não há conta de confirmados', () {
      final declined = matchWith([person('Bia', _declined)]);
      final expired = matchWith([
        person('Bia', _invited, expiresAt: DateTime(2026, 12, 26, 14)),
      ]);

      final ticket = ticketOf(declined, group: InviteHubGroup.sent);

      expect(ticket.statusLabel, 'Bia recusou');
      expect(ticket.sideNote, isNull);
      expect(ticketOf(expired, group: InviteHubGroup.sent).statusLabel,
          'Bia não respondeu');
    });
  });

  group('jogo confirmado', () {
    InviteTicketView game(DateTime at, {List<String> arrived = const []}) =>
        ticketOf(
          confirmedGame(at: at, arrived: arrived),
          group: InviteHubGroup.games,
        );

    test('a menos de 24 h mostra quanto falta', () {
      final ticket = game(DateTime(2026, 12, 26, 16));

      expectStatus(ticket, 'Confirmado', InviteTicketStatusIcon.checkCircle,
          InviteTicketTone.confirmed);
      expect(ticket.sideNote, 'em 1h20');
      expect(ticket.action, isNull);
    });

    test('a 24 h ou mais não mostra', () {
      expect(game(DateTime(2026, 12, 27, 14, 39)).sideNote, 'em 23h59');
      expect(game(DateTime(2026, 12, 27, 14, 40)).sideNote, isNull);
    });

    test('check-in aberto conta até a hora do jogo', () {
      final before = game(DateTime(2026, 12, 26, 15, 5));
      final after = game(DateTime(2026, 12, 26, 14, 30));

      expectStatus(before, 'Check-in aberto', InviteTicketStatusIcon.checkIn,
          InviteTicketTone.confirmed);
      expect(before.sideNote, 'em 25 min');
      expect(after.statusLabel, 'Check-in aberto');
      expect(after.sideNote, isNull);
    });

    test('check-in feito', () {
      final ticket = game(DateTime(2026, 12, 26, 15), arrived: [viewerUid]);

      expectStatus(ticket, 'Check-in feito', InviteTicketStatusIcon.checkCircle,
          InviteTicketTone.confirmed);
      expect(ticket.sideNote, 'em 20 min');
      expect(ticket.action, isNull);
    });

    test('check-in feito depois da hora do jogo não conta mais', () {
      final ticket = game(DateTime(2026, 12, 26, 14, 30), arrived: [viewerUid]);

      expect(ticket.statusLabel, 'Check-in feito');
      expect(ticket.sideNote, isNull);
    });

    test('janela encerrada fica no estado do jogo', () {
      expectStatus(game(DateTime(2026, 12, 24, 10)), 'Confirmado',
          InviteTicketStatusIcon.clock, InviteTicketTone.neutral);
    });
  });

  test('avaliação enviada', () {
    final ticket = ticketOf(
      reviewGame,
      group: InviteHubGroup.games,
      submitted: {'rafa'},
    );

    expectStatus(ticket, 'Avaliação enviada',
        InviteTicketStatusIcon.checkCircle, InviteTicketTone.neutral);
    expect(ticket.action, isNull);
  });

  test('jogo não realizado', () {
    final match = matchWith(
      [viewerSlot(_accepted)],
      organizer: 'Nanda',
      status: FriendlyMatchStatus.noShow,
    );

    expectStatus(ticketOf(match, group: InviteHubGroup.history),
        'Não realizado', InviteTicketStatusIcon.clock, InviteTicketTone.muted);
  });
}
