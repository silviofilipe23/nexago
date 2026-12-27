import '../../../domain/friendly_match_models.dart';
import '../../../domain/hub/invite_ticket_view.dart';

/// Um bilhete da tela com o jogo de onde ele saiu.
class HubTicketEntry {
  const HubTicketEntry({required this.match, required this.view});

  final FriendlyMatch match;
  final InviteTicketView view;

  String get id => match.id;
}

/// Em que ponto da resposta está um bilhete preso no lugar.
enum HubTicketStage {
  /// Esperando o servidor.
  sending,

  /// Aceito: a confirmação aparece no próprio bilhete.
  confirmed,

  /// Saindo para a direita (aceito).
  leavingAccepted,

  /// Saindo para a esquerda (recusado ou contraproposta).
  leavingDismissed,

  /// Fora da tela; espera a lista do servidor também soltar o jogo.
  gone;

  bool get isLeaving => this == leavingAccepted || this == leavingDismissed;
}

class HubHeldTicket {
  const HubHeldTicket({
    required this.entry,
    required this.index,
    this.stage = HubTicketStage.sending,
  });

  /// O bilhete como estava no toque: o servidor pode tirá-lo de Recebidos
  /// antes de a tela terminar de mostrar a resposta.
  final HubTicketEntry entry;

  /// Posição em Recebidos no toque.
  final int index;
  final HubTicketStage stage;

  HubHeldTicket at(HubTicketStage stage) =>
      HubHeldTicket(entry: entry, index: index, stage: stage);
}

/// O que a tela sabe das respostas em andamento, além do que o servidor
/// manda: bilhetes presos no lugar, ocupados e onde cada um caiu.
class HubTicketFlow {
  const HubTicketFlow({
    this.held = const {},
    this.busy = const {},
    this.landings = const {},
  });

  /// Convites sendo respondidos, pelo id do jogo.
  final Map<String, HubHeldTicket> held;

  /// Bilhetes com outra ação em andamento (check-in, vaga, avaliação).
  final Set<String> busy;

  /// Quantos bilhetes já caíram em cada grupo depois de aceitos.
  final Map<InviteHubGroup, int> landings;

  bool isBusy(String id) => busy.contains(id) || held.containsKey(id);

  HubTicketStage? stageOf(String id) => held[id]?.stage;

  HubTicketFlow _copy({
    Map<String, HubHeldTicket>? held,
    Set<String>? busy,
    Map<InviteHubGroup, int>? landings,
  }) =>
      HubTicketFlow(
        held: held ?? this.held,
        busy: busy ?? this.busy,
        landings: landings ?? this.landings,
      );

  HubTicketFlow withBusy(String id, {required bool busy}) => _copy(
        busy: {
          for (final other in this.busy)
            if (other != id) other,
          if (busy) id,
        },
      );

  HubTicketFlow hold(HubTicketEntry entry, int index) => _copy(
        held: {...held, entry.id: HubHeldTicket(entry: entry, index: index)},
      );

  HubTicketFlow release(String id) => _copy(
        held: {
          for (final MapEntry(:key, :value) in held.entries)
            if (key != id) key: value,
        },
      );

  HubTicketFlow advance(String id, HubTicketStage stage) => _copy(
        held: {
          for (final MapEntry(:key, :value) in held.entries)
            key: key == id ? value.at(stage) : value,
        },
      );

  HubTicketFlow landed(InviteHubGroup group) =>
      _copy(landings: {...landings, group: (landings[group] ?? 0) + 1});

  /// Esquece os que já saíram e que o servidor também tirou de Recebidos
  /// ([liveIds]): se o jogo voltar, volta como bilhete novo.
  HubTicketFlow prune(Set<String> liveIds) => _copy(
        held: {
          for (final MapEntry(:key, :value) in held.entries)
            if (value.stage != HubTicketStage.gone || liveIds.contains(key))
              key: value,
        },
      );

  /// Os bilhetes de [group] como a tela mostra. Em Recebidos, os presos
  /// ficam onde estavam; nos outros grupos, só entram quando saem de lá.
  List<HubTicketEntry> arrange(
    InviteHubGroup group,
    List<HubTicketEntry> live,
  ) {
    if (held.isEmpty) return live;
    if (group != InviteHubGroup.received) {
      return [
        for (final entry in live)
          if ((stageOf(entry.id) ?? HubTicketStage.gone) == HubTicketStage.gone)
            entry,
      ];
    }
    final stuck = [
      for (final ticket in held.values)
        if (ticket.stage != HubTicketStage.gone) ticket,
    ]..sort((a, b) => a.index.compareTo(b.index));
    final arranged = [
      for (final entry in live)
        if (!held.containsKey(entry.id)) entry,
    ];
    for (final ticket in stuck) {
      final index = ticket.index.clamp(0, arranged.length);
      arranged.insert(index, ticket.entry);
    }
    return arranged;
  }
}
