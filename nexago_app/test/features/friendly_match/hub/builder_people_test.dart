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

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  InviteTicketView sent(List<FriendlyMatchSlot> slots, {String? organizer}) =>
      ticketOf(
        matchWith(slots, organizer: organizer),
        group: InviteHubGroup.sent,
      );

  group('nomes no título', () {
    test('uma pessoa aparece com o nome inteiro', () {
      final ticket = sent([person('Fernanda Prado Lima', _invited)]);

      expect(ticket.title, 'Fernanda Prado Lima');
      expect(ticket.semanticLabel, startsWith('Abrir convite, Fernanda Prado'));
      expect(ticket.faces.single.name, 'Fernanda');
      expect(ticket.statusLabel, 'Aguardando Fernanda');
    });

    test('mais de uma, só os primeiros nomes', () {
      final names = ['Nanda Prado', ' Rafa  Lima', 'Bia Reis', 'Caio', 'Léo'];
      String title(int count) => sent([
            for (final name in names.take(count)) person(name, _invited),
          ]).title;

      expect(title(2), 'Nanda e Rafa');
      expect(title(3), 'Nanda, Rafa e Bia');
      expect(title(4), 'Nanda, Rafa e mais 2');
      expect(title(5), 'Nanda, Rafa e mais 3');
    });

    test('quem chamou sem nome vira Atleta', () {
      final match = matchWith([viewerSlot(_invited)], organizer: ' ');

      expect(ticketOf(match).title, 'Atleta');
    });
  });

  group('convidado num grupo', () {
    InviteTicketView received(List<FriendlyMatchSlot> slots) =>
        ticketOf(matchWith(slots, organizer: 'Duda'));

    test('ninguém aceitou: só a conta', () {
      final ticket = received([
        viewerSlot(_invited),
        person('Nanda', _invited),
      ]);

      expect(ticket.slotsHeadline, 'Faltam 2 vagas');
      expect(ticket.slotsDetail, '0/2 confirmados');
    });

    test('duas pessoas já vão jogar', () {
      final ticket = received([
        person('Léo Alves', _accepted),
        person('Nanda', _accepted),
        viewerSlot(_invited),
      ]);

      expect(ticket.slotsHeadline, 'Falta 1 vaga');
      expect(
        ticket.slotsDetail,
        '2/3 confirmados · Léo e Nanda vão jogar',
      );
    });

    test('depois de aceitar, a conta sobe para o canhoto', () {
      final ticket = sent([
        person('Léo', _accepted),
        viewerSlot(_accepted),
        person('Nanda', _invited),
      ], organizer: 'Duda');

      expect(ticket.title, 'Duda');
      expect(ticket.rankHolderUid, 'duda');
      expect(ticket.sideNote, '2/3 confirmados');
      expect(ticket.slotsHeadline, 'Falta 1 vaga');
      expect(ticket.slotsDetail, 'Você e Léo vão jogar');
      expect(statesOf(ticket.slotFaces), [
        InviteFaceState.accepted,
        InviteFaceState.accepted,
        InviteFaceState.waiting,
      ]);
    });

    test('quem olha vem primeiro na lista de quem vai', () {
      final three = sent([
        person('Léo', _accepted),
        person('Nanda', _accepted),
        viewerSlot(_accepted),
        person('Rafa', _invited),
      ], organizer: 'Duda');
      final alone = sent([
        viewerSlot(_accepted),
        person('Rafa', _invited),
      ], organizer: 'Duda');

      expect(three.slotsDetail, 'Você, Léo e Nanda vão jogar');
      expect(alone.slotsDetail, 'Você vai jogar');
    });

    test('vaga recusada ou vencida apaga o rosto', () {
      final ticket = received([
        person('Léo', _declined),
        person('Nanda', _expired),
        person('Rafa', _invited, expiresAt: DateTime(2026, 12, 26, 14)),
        viewerSlot(_invited),
      ]);

      expect(statesOf(ticket.slotFaces), [
        InviteFaceState.declined,
        InviteFaceState.declined,
        InviteFaceState.declined,
        InviteFaceState.mine,
      ]);
    });
  });

  group('nota de quem organiza', () {
    test('sem vaga a repor, diz quem aceitou', () {
      final one = sent([
        person('Nanda', _accepted),
        person('Rafa', _invited),
        person('Caio', _invited),
      ]);
      final two = sent([
        person('Nanda', _accepted),
        person('Léo', _accepted),
        person('Caio', _invited),
      ]);

      expect(one.noteStrong, 'Faltam 2 vagas.');
      expect(one.noteRest, 'Nanda já aceitou.');
      expect(two.noteStrong, 'Falta 1 vaga.');
      expect(two.noteRest, 'Nanda e Léo já aceitaram.');
    });

    test('ninguém respondeu: só as vagas', () {
      final ticket = sent([person('Rafa', _invited), person('Bia', _invited)]);

      expect(ticket.noteStrong, 'Faltam 2 vagas.');
      expect(ticket.noteRest, isNull);
    });

    test('com vaga a repor, diz quem ainda não respondeu', () {
      InviteTicketView waiting(List<String> names) => sent([
            person('Bia', _declined),
            for (final name in names) person(name, _invited),
          ]);

      expect(
          waiting(['Rafa', 'Caio']).noteRest, 'Rafa e Caio não responderam.');
      expect(waiting(['Rafa', 'Caio', 'Léo']).noteRest,
          '3 pessoas não responderam.');
    });

    test('com vaga a repor e ninguém pendente, só as vagas', () {
      final ticket = sent([
        person('Nanda', _accepted),
        person('Bia', _declined),
      ]);

      expect(ticket.noteStrong, 'Falta 1 vaga.');
      expect(ticket.noteRest, isNull);
    });

    test('no 1:1 não há nota', () {
      final ticket = sent([person('Bia', _declined)]);

      expect(ticket.noteStrong, isNull);
      expect(ticket.noteRest, isNull);
      expect(statesOf(ticket.faces), [InviteFaceState.declined]);
    });
  });

  group('check-in', () {
    InviteTicketView game(List<String> others, List<String> arrived) =>
        ticketOf(
          confirmedGame(
            at: DateTime(2026, 12, 26, 15),
            others: others,
            arrived: arrived,
          ),
          group: InviteHubGroup.games,
        );

    test('ninguém chegou: sem nota nem selo', () {
      final ticket = game(['Léo'], []);

      expect(ticket.noteStrong, isNull);
      expect(ticket.noteRest, isNull);
      expect(statesOf(ticket.faces), everyElement(InviteFaceState.none));
    });

    test('quem já chegou, no plural', () {
      final two = game(['Léo', 'Duda'], ['nanda', 'léo']);
      final three = game(['Léo', 'Duda'], ['nanda', 'léo', 'duda']);

      expect(two.noteStrong, 'Nanda e Léo');
      expect(two.noteRest, 'já fizeram check-in.');
      expect(three.noteStrong, '3 pessoas');
      expect(three.noteRest, 'já fizeram check-in.');
    });

    test('depois do seu check-in, quem chegou e quem falta', () {
      final ticket = game(['Léo', 'Duda'], [viewerUid, 'nanda']);

      expect(ticket.noteStrong, 'Você e Nanda chegaram.');
      expect(ticket.noteRest, 'Faltam Léo e Duda.');
      expect(statesOf(ticket.faces), [
        InviteFaceState.arrived,
        InviteFaceState.none,
        InviteFaceState.none,
      ]);
    });

    test('só você chegou', () {
      final oneOnOne = game([], [viewerUid]);
      final group = game(['Léo', 'Duda'], [viewerUid]);

      expect(oneOnOne.noteStrong, 'Você chegou.');
      expect(oneOnOne.noteRest, 'Falta Nanda.');
      expect(group.noteRest, 'Faltam 3 pessoas.');
    });

    test('todos chegaram e o jogo ainda não fechou: não falta ninguém', () {
      final ticket = game([], [viewerUid, 'nanda']);

      expect(ticket.noteStrong, 'Você e Nanda chegaram.');
      expect(ticket.noteRest, isNull);
    });
  });

  group('avaliação enviada', () {
    test('no 1:1, fica oculta até a outra pessoa avaliar', () {
      final ticket = ticketOf(
        reviewGame,
        group: InviteHubGroup.games,
        submitted: {'rafa'},
      );

      expect(ticket.noteStrong, 'Fica oculta');
      expect(ticket.noteRest, 'até Rafa também avaliar.');
    });

    test('no grupo, até os outros avaliarem', () {
      final ticket = ticketOf(
        matchWith(
          [viewerSlot(_accepted), person('Léo', _accepted)],
          organizer: 'Nanda',
          status: FriendlyMatchStatus.completed,
        ),
        group: InviteHubGroup.games,
        submitted: {'nanda', 'léo'},
      );

      expect(ticket.noteStrong, 'Fica oculta');
      expect(ticket.noteRest, 'até os outros avaliarem.');
    });
  });

  group('compatibilidade', () {
    InviteTicketView game(List<FriendlyMatchSlot> others) => ticketOf(
          matchWith(
            [viewerSlot(_accepted, score: 88), ...others],
            organizer: 'Nanda',
            status: FriendlyMatchStatus.confirmed,
          ),
          group: InviteHubGroup.games,
        );

    test('aparece ao lado de um rosto só', () {
      expect(game([]).compatibility, 88);
    });

    test('some com a pilha de rostos', () {
      expect(game([person('Léo', _accepted)]).compatibility, isNull);
    });
  });

  test('histórico de convite recusado ainda diz quem era', () {
    final match = matchWith(
      [person('Bia Reis', _declined)],
      status: FriendlyMatchStatus.unfilled,
    );

    final ticket = ticketOf(match, group: InviteHubGroup.history);

    expect(ticket.title, 'Bia Reis');
    expect(namesOf(ticket.faces), ['Bia']);
  });
}
