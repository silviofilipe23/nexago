import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/friendly_match/domain/friendly_match_models.dart';
import 'package:nexago_app/features/friendly_match/domain/hub/invite_ticket_view.dart';

import 'builder_test_support.dart';
import 'hub_scenario.dart';

const _invited = FriendlySlotStatus.invited;
const _accepted = FriendlySlotStatus.accepted;
const _declined = FriendlySlotStatus.declined;
const _countered = FriendlySlotStatus.countered;

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  group('aceitar', () {
    InviteTicketAccepted? accepting(List<FriendlyMatchSlot> others) => ticketOf(
          matchWith([viewerSlot(_invited), ...others], organizer: 'Duda'),
        ).accepted;

    test('a última vaga do grupo fecha o jogo', () {
      final accepted = accepting([person('Léo', _accepted)]);

      expect(accepted?.title, 'Deu match!');
      expect(accepted?.landsIn, InviteHubGroup.games);
      expect(statesOf(accepted?.slotFaces ?? const []), [
        InviteFaceState.accepted,
        InviteFaceState.accepted,
      ]);
      expect(accepted?.slotsHeadline, isNull);
      expect(accepted?.slotsDetail, 'Você e Léo vão jogar');
    });

    test('com mais vagas, conta as que ainda faltam', () {
      final accepted =
          accepting([person('Léo', _invited), person('Nanda', _declined)]);

      expect(accepted?.statusLabel, 'Presença confirmada');
      expect(accepted?.body, 'Faltam 2 vagas para fechar o jogo.');
      expect(accepted?.landsIn, InviteHubGroup.sent);
      expect(statesOf(accepted?.slotFaces ?? const []), [
        InviteFaceState.accepted,
        InviteFaceState.waiting,
        InviteFaceState.declined,
      ]);
      expect(accepted?.slotsHeadline, 'Faltam 2 vagas');
      expect(accepted?.slotsDetail, 'Você vai jogar');
    });

    test('organizador que aceita a contraproposta fecha o jogo', () {
      final match = matchWith(
        [person('Caio', _countered, counter: counterBy('caio'))],
      );

      final ticket = ticketOf(match);

      expect(ticket.accepted?.title, 'Deu match!');
      expect(ticket.accepted?.landsIn, InviteHubGroup.games);
    });
  });

  group('horário alternativo', () {
    test('o primeiro que ainda não passou', () {
      final ticket = ticketOf(caioCalls(alternatives: [
        DateTime(2026, 12, 26, 14),
        DateTime(2026, 12, 26, 20),
        DateTime(2026, 12, 28, 9),
      ]));

      expect(ticket.alternative?.time, DateTime(2026, 12, 26, 20));
      expect(ticket.alternative?.title, 'Também pode hoje 20:00');
      expect(ticket.alternative?.buttonLabel, 'Sugerir 20:00');
    });

    test('a partir de 7 dias, a data', () {
      final ticket =
          ticketOf(caioCalls(alternatives: [DateTime(2027, 1, 12, 9, 30)]));

      expect(ticket.alternative?.title, 'Também pode 12 jan 09:30');
    });

    test('todos já passaram: nenhum', () {
      final ticket =
          ticketOf(caioCalls(alternatives: [DateTime(2026, 12, 26, 14)]));

      expect(ticket.alternative, isNull);
    });

    test('só no 1:1', () {
      final match = matchWith(
        [viewerSlot(_invited), person('Léo', _invited)],
        organizer: 'Caio',
        alternatives: [DateTime(2026, 12, 28, 9)],
      );

      expect(ticketOf(match).alternative, isNull);
    });

    test('não para o organizador que responde a contraproposta', () {
      final match = matchWith(
        [person('Caio', _countered, counter: counterBy('caio'))],
        alternatives: [DateTime(2026, 12, 28, 9)],
      );

      expect(ticketOf(match).alternative, isNull);
    });
  });

  group('recado', () {
    test('em branco vira nulo', () {
      expect(ticketOf(caioCalls(message: '  ')).message, isNull);
      expect(ticketOf(caioCalls()).message, isNull);
    });

    test('só aparece em Recebidos', () {
      final match = caioCalls(message: 'Bora?');

      expect(ticketOf(match).message, '“Bora?”');
      expect(ticketOf(match, group: InviteHubGroup.sent).message, isNull);
    });

    test('na contraproposta, o recado é o dela', () {
      FriendlyMatch countered(String? message) => matchWith(
            [
              person('Caio', _countered,
                  counter: counterBy('caio', message: message)),
            ],
            message: 'Bora treinar?',
          );

      expect(ticketOf(countered('Só consigo de manhã.')).message,
          '“Só consigo de manhã.”');
      // O recado do convite é de quem olha: não pode sair na boca de Caio.
      expect(ticketOf(countered(null)).message, isNull);
    });
  });

  group('repor vaga', () {
    test('mira a primeira vaga aberta, também a vencida', () {
      final match = matchWith([
        person('Nanda', _accepted),
        person('Rafa', _invited, expiresAt: DateTime(2026, 12, 26, 14)),
        person('Bia', _declined),
      ]);

      final ticket = ticketOf(match, group: InviteHubGroup.sent);

      expect(ticket.action?.kind, InviteTicketActionKind.fillSlot);
      expect(ticket.action?.slotIndex, 1);
      expect(ticket.action?.isPrimary, isTrue);
    });

    test('vale no 1:1', () {
      final ticket = ticketOf(
        matchWith([person('Bia', _declined)]),
        group: InviteHubGroup.sent,
      );

      expect(ticket.action?.slotIndex, 0);
    });
  });

  test('avaliar em grupo passa para a próxima pessoa', () {
    final match = matchWith(
      [viewerSlot(_accepted), person('Léo', _accepted)],
      organizer: 'Nanda Prado',
      status: FriendlyMatchStatus.completed,
    );
    InviteTicketAction? after(Set<String> submitted) => ticketOf(
          match,
          group: InviteHubGroup.games,
          submitted: submitted,
        ).action;

    expect(after({})?.label, 'Avaliar Nanda');
    expect(after({})?.revieweeUid, 'nanda prado');
    expect(after({'nanda prado'})?.label, 'Avaliar Léo');
    expect(after({'nanda prado'})?.revieweeUid, 'léo');
    expect(after({'nanda prado', 'léo'}), isNull);
  });

  test('convite enviado se lê como convite, jogo como jogo', () {
    final sent = ticketOf(leoInvite, group: InviteHubGroup.sent);

    expect(
      sent.semanticLabel,
      'Abrir convite, Léo. Amistoso · Beach tennis, qua, 30 dez às 07:00, '
      'Local a combinar. Aguardando Léo',
    );
  });
}
