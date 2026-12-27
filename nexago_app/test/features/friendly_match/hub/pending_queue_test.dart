import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/friendly_match/domain/friendly_match_models.dart';
import 'package:nexago_app/features/friendly_match/domain/hub/invite_hub_pending.dart';
import 'package:nexago_app/features/friendly_match/domain/hub/invite_ticket_builder.dart';
import 'package:nexago_app/features/friendly_match/domain/hub/invite_ticket_view.dart';

import 'hub_scenario.dart';

/// Bilhete mínimo: a fila só olha prazo, resposta e ação.
InviteTicketView _ticket(
  String id,
  InviteHubGroup group, {
  bool canRespond = false,
  String? urgency,
  InviteTicketActionKind? action,
}) =>
    InviteTicketView(
      matchId: id,
      group: group,
      statusLabel: '',
      statusIcon: InviteTicketStatusIcon.clock,
      tone: InviteTicketTone.neutral,
      urgency: urgency,
      dayLabel: '',
      timeLabel: '',
      dateLabel: '',
      weekdayShort: '',
      dayNumber: '',
      monthShort: '',
      placeLabel: '',
      faces: const [],
      title: '',
      subtitle: '',
      canRespond: canRespond,
      action: action == null
          ? null
          : InviteTicketAction(kind: action, label: action.name),
      semanticLabel: '',
    );

List<String> _ids(List<InviteHubPendingItem> queue) =>
    [for (final item in queue) item.matchId];

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  test('cenário inteiro: do mais urgente ao menos', () {
    List<InviteTicketView> tickets(
      List<FriendlyMatch> matches,
      InviteHubGroup group,
    ) =>
        [
          for (final match in matches)
            buildInviteTicket(
              match: match,
              uid: viewerUid,
              now: scenarioNow,
              group: group,
            ),
        ];

    final queue = inviteHubPendingQueue(
      received: tickets(scenarioReceived, InviteHubGroup.received),
      sent: tickets(scenarioSent, InviteHubGroup.sent),
      games: tickets(scenarioGames, InviteHubGroup.games),
    );

    expect(_ids(queue), ['duda', 'check', 'caio', 'vaga', 'rafa']);
    expect([
      for (final item in queue) item.group,
    ], [
      InviteHubGroup.received,
      InviteHubGroup.games,
      InviteHubGroup.received,
      InviteHubGroup.sent,
      InviteHubGroup.games,
    ]);
  });

  test('dentro da faixa vale a ordem em que chegaram', () {
    const received = InviteHubGroup.received;
    const sent = InviteHubGroup.sent;
    const games = InviteHubGroup.games;

    final queue = inviteHubPendingQueue(
      received: [
        _ticket('calmo-1', received, canRespond: true),
        _ticket('urgente-1', received, canRespond: true, urgency: 'restam 5h'),
        _ticket('calmo-2', received, canRespond: true),
        _ticket('urgente-2', received,
            canRespond: true, urgency: 'restam 1h20'),
      ],
      sent: [
        _ticket('vaga-1', sent, action: InviteTicketActionKind.fillSlot),
        _ticket('vaga-2', sent, action: InviteTicketActionKind.fillSlot),
      ],
      games: [
        _ticket('nota-1', games, action: InviteTicketActionKind.review),
        _ticket('check-1', games, action: InviteTicketActionKind.checkIn),
        _ticket('nota-2', games, action: InviteTicketActionKind.review),
        _ticket('check-2', games, action: InviteTicketActionKind.checkIn),
      ],
    );

    expect(_ids(queue), [
      'urgente-1',
      'urgente-2',
      'check-1',
      'check-2',
      'calmo-1',
      'calmo-2',
      'vaga-1',
      'vaga-2',
      'nota-1',
      'nota-2',
    ]);
  });

  test('bilhete que não espera você fica de fora', () {
    final queue = inviteHubPendingQueue(
      received: const [],
      sent: [_ticket('espera', InviteHubGroup.sent)],
      games: [_ticket('confirmado', InviteHubGroup.games)],
    );

    expect(queue, isEmpty);
  });
}
