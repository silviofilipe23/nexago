import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/friendly_match/domain/friendly_match_models.dart';
import 'package:nexago_app/features/friendly_match/domain/hub/invite_ticket_view.dart';

import 'builder_test_support.dart';
import 'hub_scenario.dart';

/// Cada jogo do cenário vira o bilhete das pranchas aprovadas. O esporte sai
/// com a grafia do catálogo do app ("Beach tennis"), não a da prancha.
void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  void expectStub(
    InviteTicketView ticket, {
    required String status,
    required InviteTicketStatusIcon icon,
    required InviteTicketTone tone,
    String? urgency,
    String? sideNote,
    required String day,
    required String time,
    required String date,
    required String place,
    bool placeUndefined = false,
  }) {
    expect(ticket.statusLabel, status);
    expect(ticket.statusIcon, icon);
    expect(ticket.tone, tone);
    expect(ticket.urgency, urgency);
    expect(ticket.sideNote, sideNote);
    expect(ticket.dayLabel, day);
    expect(ticket.timeLabel, time);
    expect(ticket.dateLabel, date);
    expect(ticket.placeLabel, place);
    expect(ticket.placeUndefined, placeUndefined);
  }

  test('convite em grupo de Duda, com prazo curto', () {
    final ticket = ticketOf(dudaInvite);

    expect(ticket.matchId, 'duda');
    expect(ticket.group, InviteHubGroup.received);
    expectStub(
      ticket,
      status: 'Responda até 17:00',
      icon: InviteTicketStatusIcon.clock,
      tone: InviteTicketTone.urgent,
      urgency: 'restam 2h20',
      day: 'Hoje',
      time: '18:00',
      date: 'sáb, 26 dez',
      place: 'Areia Norte',
    );
    expect(ticket.title, 'Duda');
    expect(ticket.subtitle, 'Amistoso · Beach tennis');
    expect(ticket.rankHolderUid, 'duda');
    expect(ticket.compatibility, 94);
    expect(ticket.message, '“Falta gente pra fechar a quadra. Bora?”');
    expect(namesOf(ticket.faces), ['Duda']);
    expect(statesOf(ticket.faces), [InviteFaceState.none]);
    expect(namesOf(ticket.slotFaces), ['Léo', viewerName, 'Nanda']);
    expect(statesOf(ticket.slotFaces), [
      InviteFaceState.accepted,
      InviteFaceState.mine,
      InviteFaceState.waiting,
    ]);
    expect(
      [for (final face in ticket.slotFaces) face.isViewer],
      [false, true, false],
    );
    expect(ticket.slotsHeadline, 'Faltam 2 vagas');
    expect(ticket.slotsDetail, '1/3 confirmados · Léo vai jogar');
    expect(ticket.noteStrong, isNull);
    expect(ticket.noteRest, isNull);
    expect(ticket.alternative, isNull);
    expect(ticket.action, isNull);
    expect(ticket.canRespond, isTrue);
    expect(ticket.accepted?.statusLabel, 'Presença confirmada');
    expect(ticket.accepted?.title, 'Presença confirmada!');
    expect(ticket.accepted?.body, 'Falta 1 vaga para fechar o jogo.');
    expect(ticket.accepted?.landsIn, InviteHubGroup.sent);
    final after = ticket.accepted?.slotFaces ?? const [];
    expect(namesOf(after), ['Léo', viewerName, 'Nanda']);
    expect(statesOf(after), [
      InviteFaceState.accepted,
      InviteFaceState.accepted,
      InviteFaceState.waiting,
    ]);
    expect([for (final face in after) face.isViewer], [false, true, false]);
    expect(ticket.accepted?.slotsHeadline, 'Falta 1 vaga');
    expect(ticket.accepted?.slotsDetail, 'Você e Léo vão jogar');
    expect(
      ticket.semanticLabel,
      'Abrir convite, Duda. Amistoso · Beach tennis, sáb, 26 dez às 18:00, '
      'Areia Norte. Responda até 17:00',
    );
  });

  test('convite 1:1 de Caio, sem pressa e com horário alternativo', () {
    final ticket = ticketOf(caioInvite);

    expectStub(
      ticket,
      status: 'Responda até amanhã, 07:00',
      icon: InviteTicketStatusIcon.clock,
      tone: InviteTicketTone.neutral,
      day: 'Amanhã',
      time: '08:00',
      date: 'dom, 27 dez',
      place: 'Arena Beira Lago',
    );
    expect(ticket.title, 'Caio');
    expect(ticket.subtitle, 'Formar dupla · Vôlei de praia');
    expect(ticket.rankHolderUid, 'caio');
    expect(ticket.compatibility, 88);
    expect(
      ticket.message,
      '“Procuro dupla pro Circuito Cerrado. Topa um treino pra testar?”',
    );
    expect(ticket.slotFaces, isEmpty);
    expect(ticket.slotsHeadline, isNull);
    expect(ticket.slotsDetail, isNull);
    expect(ticket.alternative?.time, DateTime(2026, 12, 27, 10));
    // Domingo é amanhã no cenário, mas a prancha aprovada diz o dia.
    expect(ticket.alternative?.title, 'Também pode dom 10:00');
    expect(ticket.alternative?.subtitle, 'Horário que Caio ofereceu');
    expect(ticket.alternative?.buttonLabel, 'Sugerir 10:00');
    expect(ticket.accepted?.statusLabel, 'Confirmado');
    expect(ticket.accepted?.title, 'Deu match!');
    expect(ticket.accepted?.body, 'Jogo confirmado');
    expect(ticket.accepted?.landsIn, InviteHubGroup.games);
    expect(ticket.accepted?.slotFaces, isEmpty);
    expect(ticket.accepted?.slotsHeadline, isNull);
    expect(ticket.accepted?.slotsDetail, isNull);
  });

  test('treino que quem olha organiza, com a vaga de Bia a repor', () {
    final ticket = ticketOf(openSlotMatch, group: InviteHubGroup.sent);

    expectStub(
      ticket,
      status: 'Bia recusou',
      icon: InviteTicketStatusIcon.declined,
      tone: InviteTicketTone.declined,
      sideNote: '1/3 confirmados',
      day: 'Terça',
      time: '19:30',
      date: 'ter, 29 dez',
      place: 'Arena Cerrado',
    );
    expect(ticket.title, 'Nanda, Rafa e Bia');
    expect(ticket.subtitle, 'Treino · Futevôlei');
    expect(ticket.rankHolderUid, isNull);
    expect(ticket.compatibility, isNull);
    expect(namesOf(ticket.faces), ['Nanda', 'Rafa', 'Bia']);
    expect(statesOf(ticket.faces), [
      InviteFaceState.accepted,
      InviteFaceState.waiting,
      InviteFaceState.declined,
    ]);
    expect(ticket.slotFaces, isEmpty);
    expect(ticket.noteStrong, 'Faltam 2 vagas.');
    expect(ticket.noteRest, 'Rafa não respondeu.');
    expect(ticket.action?.kind, InviteTicketActionKind.fillSlot);
    expect(ticket.action?.label, 'Repor vaga');
    expect(ticket.action?.slotIndex, 2);
    expect(ticket.canRespond, isFalse);
    expect(ticket.accepted, isNull);
  });

  test('convite 1:1 para Léo, sem local', () {
    final ticket = ticketOf(leoInvite, group: InviteHubGroup.sent);

    expectStub(
      ticket,
      status: 'Aguardando Léo',
      icon: InviteTicketStatusIcon.hourglass,
      tone: InviteTicketTone.waiting,
      day: 'Quarta',
      time: '07:00',
      date: 'qua, 30 dez',
      place: 'Local a combinar',
      placeUndefined: true,
    );
    expect(ticket.title, 'Léo');
    expect(ticket.rankHolderUid, 'leo');
    expect(ticket.compatibility, 91);
    expect(statesOf(ticket.faces), [InviteFaceState.none]);
    expect(ticket.noteStrong, isNull);
    expect(ticket.noteRest, isNull);
    expect(ticket.isPending, isFalse);
  });

  test('jogo de hoje com check-in aberto e Nanda na arena', () {
    final ticket = ticketOf(checkInGame, group: InviteHubGroup.games);

    expectStub(
      ticket,
      status: 'Check-in aberto',
      icon: InviteTicketStatusIcon.checkIn,
      tone: InviteTicketTone.confirmed,
      sideNote: 'em 1h20',
      day: 'Hoje',
      time: '16:00',
      date: 'sáb, 26 dez',
      place: 'Arena Beira Lago',
    );
    expect(ticket.title, 'Nanda, Léo e Duda');
    expect(ticket.subtitle, 'Amistoso · Beach tennis');
    expect(ticket.rankHolderUid, isNull);
    expect(ticket.compatibility, isNull);
    expect(namesOf(ticket.faces), ['Nanda', 'Léo', 'Duda']);
    expect(statesOf(ticket.faces), [
      InviteFaceState.arrived,
      InviteFaceState.none,
      InviteFaceState.none,
    ]);
    expect(ticket.noteStrong, 'Nanda');
    expect(ticket.noteRest, 'já fez check-in.');
    expect(ticket.action?.kind, InviteTicketActionKind.checkIn);
    expect(ticket.action?.label, 'Fazer check-in');
    expect(
      ticket.semanticLabel,
      'Abrir jogo com Nanda, Léo e Duda. Amistoso · Beach tennis, '
      'sáb, 26 dez às 16:00, Arena Beira Lago. Check-in aberto',
    );
  });

  test('treino de quinta com Rafa, falta avaliar', () {
    final ticket = ticketOf(reviewGame, group: InviteHubGroup.games);

    expectStub(
      ticket,
      status: 'Aguardando avaliação',
      icon: InviteTicketStatusIcon.star,
      tone: InviteTicketTone.review,
      day: 'Quinta',
      time: '18:00',
      date: 'qui, 24 dez',
      place: 'Areia Norte',
    );
    expect(ticket.title, 'Rafa');
    expect(ticket.rankHolderUid, 'rafa');
    expect(statesOf(ticket.faces), [InviteFaceState.none]);
    expect(ticket.noteStrong, isNull);
    expect(ticket.noteRest, isNull);
    expect(ticket.action?.kind, InviteTicketActionKind.review);
    expect(ticket.action?.label, 'Avaliar Rafa');
    expect(ticket.action?.revieweeUid, 'rafa');
    expect(ticket.action?.isPrimary, isFalse);
  });

  group('histórico', () {
    void expectPast(
      FriendlyMatch match, {
      required String weekday,
      required String day,
      required String time,
      required String title,
      required String subtitle,
      required String place,
      required String status,
      required InviteTicketStatusIcon icon,
      required InviteTicketTone tone,
    }) {
      final ticket = ticketOf(match, group: InviteHubGroup.history);

      expect(ticket.weekdayShort, weekday);
      expect(ticket.dayNumber, day);
      expect(ticket.monthShort, 'dez');
      expect(ticket.timeLabel, time);
      expect(ticket.title, title);
      expect(ticket.subtitle, subtitle);
      expect(ticket.placeLabel, place);
      expect(ticket.statusLabel, status);
      expect(ticket.statusIcon, icon);
      expect(ticket.tone, tone);
      expect(ticket.isPending, isFalse);
      expect(ticket.message, isNull);
      expect(ticket.slotFaces, isEmpty);
      expect(ticket.semanticLabel, startsWith('Abrir jogo com $title. '));
    }

    test('jogo concluído com Bia', () {
      expectPast(
        historyDone,
        weekday: 'sáb',
        day: '19',
        time: '17:00',
        title: 'Bia',
        subtitle: 'Amistoso · Beach tennis',
        place: 'Arena Beira Lago',
        status: 'Concluído',
        icon: InviteTicketStatusIcon.checkCircle,
        tone: InviteTicketTone.confirmed,
      );
    });

    test('jogo cancelado com Caio e Léo', () {
      expectPast(
        historyCancelled,
        weekday: 'ter',
        day: '15',
        time: '19:00',
        title: 'Caio e Léo',
        subtitle: 'Treino · Futevôlei',
        place: 'Praia do Lago',
        status: 'Cancelado',
        icon: InviteTicketStatusIcon.declined,
        tone: InviteTicketTone.declined,
      );
    });

    test('convite de Nanda que não fechou', () {
      expectPast(
        historyUnfilled,
        weekday: 'dom',
        day: '13',
        time: '09:00',
        title: 'Nanda',
        subtitle: 'Formar dupla · Padel',
        place: 'Local a combinar',
        status: 'Não fechou',
        icon: InviteTicketStatusIcon.clock,
        tone: InviteTicketTone.muted,
      );
    });
  });
}
