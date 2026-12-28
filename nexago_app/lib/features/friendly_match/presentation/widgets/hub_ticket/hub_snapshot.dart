import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/friendly_match_models.dart';
import '../../../domain/hub/invite_hub_pending.dart';
import '../../../domain/hub/invite_ticket_builder.dart';
import '../../../domain/hub/invite_ticket_view.dart';
import 'hub_segmented.dart';
import 'hub_ticket_flow.dart';

enum HubLoad { loading, failed, ready }

/// Um grupo do hub, pronto para a lista desenhar.
class HubGroupData {
  const HubGroupData({
    required this.group,
    required this.load,
    this.entries = const [],
  });

  final InviteHubGroup group;
  final HubLoad load;
  final List<HubTicketEntry> entries;

  bool get isEmpty => load == HubLoad.ready && entries.isEmpty;
}

/// Os quatro grupos num instante, já com as respostas em andamento.
class HubSnapshot {
  const HubSnapshot._({required this.groups, required this.flow});

  factory HubSnapshot.build({
    required Map<InviteHubGroup, AsyncValue<List<FriendlyMatch>>> matches,
    required HubTicketFlow flow,
    required String uid,
    required DateTime now,
    required Map<String, Set<String>> submittedReviews,
  }) {
    HubGroupData read(InviteHubGroup group) {
      final source = matches[group] ?? const AsyncLoading();
      final live = source.valueOrNull;
      if (source.hasError) {
        return HubGroupData(group: group, load: HubLoad.failed);
      }
      if (live == null) {
        return HubGroupData(group: group, load: HubLoad.loading);
      }
      final entries = [
        for (final match in live)
          HubTicketEntry(
            match: match,
            view: buildInviteTicket(
              match: match,
              uid: uid,
              now: now,
              group: group,
              submittedReviewees: submittedReviews[match.id] ?? const {},
            ),
          ),
      ];
      return HubGroupData(
        group: group,
        load: HubLoad.ready,
        entries: flow.arrange(group, entries),
      );
    }

    return HubSnapshot._(
      flow: flow,
      groups: {for (final group in InviteHubGroup.values) group: read(group)},
    );
  }

  final Map<InviteHubGroup, HubGroupData> groups;
  final HubTicketFlow flow;

  HubGroupData of(InviteHubGroup group) =>
      groups[group] ?? HubGroupData(group: group, load: HubLoad.loading);

  /// Nada em grupo nenhum: quem olha ainda está chegando.
  bool get isBlank => groups.values.every((group) => group.isEmpty);

  /// O bilhete confirmado conta em Recebidos até começar a sair.
  int _countOf(InviteHubGroup group) => of(group)
      .entries
      .where((entry) => !(flow.stageOf(entry.id)?.isLeaving ?? false))
      .length;

  List<HubTab> get tabs => [
        for (final group in InviteHubGroup.values)
          HubTab(
            group: group,
            count: group == InviteHubGroup.history ? 0 : _countOf(group),
            landings: flow.landings[group] ?? 0,
          ),
      ];

  /// A fila do "esperam você": o que já foi respondido sai na hora.
  List<InviteHubPendingItem> get pending {
    List<InviteTicketView> views(InviteHubGroup group) => [
          for (final entry in of(group).entries)
            if ((flow.stageOf(entry.id) ?? HubTicketStage.sending) ==
                HubTicketStage.sending)
              entry.view,
        ];
    return inviteHubPendingQueue(
      received: views(InviteHubGroup.received),
      sent: views(InviteHubGroup.sent),
      games: views(InviteHubGroup.games),
    );
  }
}
