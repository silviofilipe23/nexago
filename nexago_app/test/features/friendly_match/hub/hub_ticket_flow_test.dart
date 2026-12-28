import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/friendly_match/domain/friendly_match_models.dart';
import 'package:nexago_app/features/friendly_match/domain/hub/invite_ticket_builder.dart';
import 'package:nexago_app/features/friendly_match/domain/hub/invite_ticket_view.dart';
import 'package:nexago_app/features/friendly_match/presentation/widgets/hub_ticket/hub_ticket_flow.dart';

import 'hub_scenario.dart';

void main() {
  HubTicketEntry entry(FriendlyMatch match, InviteHubGroup group) =>
      HubTicketEntry(
        match: match,
        view: buildInviteTicket(
          match: match,
          uid: viewerUid,
          now: scenarioNow,
          group: group,
        ),
      );
  late final HubTicketEntry duda;
  late final HubTicketEntry caio;
  setUpAll(() async {
    // As datas em português têm de estar carregadas antes de montar a view.
    await initializeDateFormatting('pt_BR');
    duda = entry(dudaInvite, InviteHubGroup.received);
    caio = entry(caioInvite, InviteHubGroup.received);
  });
  List<String> ids(List<HubTicketEntry> entries) => [
        for (final e in entries) e.id,
      ];

  test('bilhete preso fica na posição do toque, sem a lista do servidor', () {
    final flow = const HubTicketFlow().hold(caio, 1);

    expect(ids(flow.arrange(InviteHubGroup.received, [duda])), [
      'duda',
      'caio',
    ]);
  });

  test('dois presos ao mesmo tempo mantêm a ordem', () {
    final flow = const HubTicketFlow().hold(caio, 1).hold(duda, 0);

    expect(ids(flow.arrange(InviteHubGroup.received, const [])), [
      'duda',
      'caio',
    ]);
  });

  test('o destino só recebe o jogo quando ele sai de Recebidos', () {
    final sent = [entry(dudaInvite, InviteHubGroup.sent)];
    final held = const HubTicketFlow().hold(duda, 0);
    final gone = held.advance('duda', HubTicketStage.gone);

    expect(held.arrange(InviteHubGroup.sent, sent), isEmpty);
    expect(ids(gone.arrange(InviteHubGroup.sent, sent)), ['duda']);
  });

  test('o que saiu não reaparece enquanto o servidor não solta', () {
    final gone = const HubTicketFlow()
        .hold(duda, 0)
        .advance('duda', HubTicketStage.gone);

    expect(ids(gone.arrange(InviteHubGroup.received, [duda, caio])), ['caio']);
    expect(gone.prune({'duda', 'caio'}).held, contains('duda'));
    expect(gone.prune({'caio'}).held, isEmpty);
  });

  test('a poda não solta quem ainda está respondendo', () {
    final flow = const HubTicketFlow().hold(duda, 0);

    expect(flow.prune(const {}).isBusy('duda'), isTrue);
  });
}
