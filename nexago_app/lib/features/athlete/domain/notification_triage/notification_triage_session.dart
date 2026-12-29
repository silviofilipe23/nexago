import 'package:flutter/foundation.dart';

/// A ordem que o atleta deu ao baralho. Só em memória; sobrevive a sair e
/// voltar para a tela, não a reabrir o app.
@immutable
class TriageDeckOrder {
  const TriageDeckOrder({this.front = const [], this.deferred = const []});

  /// Trazidos para a frente, o mais recente primeiro.
  final List<String> front;

  /// "Depois", na ordem em que foram adiados.
  final List<String> deferred;

  TriageDeckOrder defer(String id) => TriageDeckOrder(
    front: _without(front, id),
    deferred: [..._without(deferred, id), id],
  );

  TriageDeckOrder bringToFront(String id) => TriageDeckOrder(
    front: [id, ..._without(front, id)],
    deferred: _without(deferred, id),
  );
}

List<String> _without(List<String> ids, String id) => [
  for (final other in ids)
    if (other != id) other,
];

/// De onde veio a dispensa; decide o texto do aviso.
enum TriageDismissalKind { single, pile, news }

/// A dispensa que ainda dá para desfazer.
@immutable
class TriageUndo {
  const TriageUndo({required this.ids, required this.kind});

  final Set<String> ids;
  final TriageDismissalKind kind;

  /// Texto do aviso, ao lado de "Desfazer".
  String get label => switch (kind) {
    TriageDismissalKind.single => 'Dispensada',
    TriageDismissalKind.pile => 'Pilha limpa',
    TriageDismissalKind.news => 'Novidades limpas',
  };
}

/// A recusa de um convite de dupla feita no próprio cartão.
enum TriageDeclineStage {
  /// Esperando o servidor.
  sending,

  /// Recusado: o cartão mostra o desfecho.
  declined,

  /// O cartão já saiu; mora em Novidades.
  settled,
}

/// O que o atleta fez com a tela desde que a abriu. Imutável.
@immutable
class NotificationTriageSession {
  const NotificationTriageSession({
    this.order = const TriageDeckOrder(),
    this.unreadOnly = false,
    this.openPiles = const {},
    this.dismissedIds = const {},
    this.undo,
    this.declines = const {},
  });

  final TriageDeckOrder order;
  final bool unreadOnly;

  /// `tournamentId` das pilhas abertas.
  final Set<String> openPiles;

  /// Escondidas pela sessão: a dispensa em [undo] e as já gravadas.
  final Set<String> dismissedIds;

  /// A dispensa em aberto; `null` sem nada a desfazer.
  final TriageUndo? undo;

  /// Recusas por id da notificação.
  final Map<String, TriageDeclineStage> declines;

  NotificationTriageSession defer(String id) =>
      copyWith(order: order.defer(id));

  NotificationTriageSession bringToFront(String id) =>
      copyWith(order: order.bringToFront(id));

  NotificationTriageSession togglePile(String tournamentId) => copyWith(
    openPiles: openPiles.contains(tournamentId)
        ? openPiles.difference({tournamentId})
        : {...openPiles, tournamentId},
  );

  /// Esconde [ids] e abre o desfazer, no lugar do que estivesse aberto.
  NotificationTriageSession dismiss(
    Set<String> ids,
    TriageDismissalKind kind,
  ) => copyWith(
    dismissedIds: {...dismissedIds, ...ids},
    undo: () => TriageUndo(ids: ids, kind: kind),
  );

  NotificationTriageSession undoDismissal() => copyWith(
    dismissedIds: dismissedIds.difference(undo?.ids ?? const {}),
    undo: () => null,
  );

  /// O prazo passou: continuam escondidas, sem volta.
  NotificationTriageSession closeUndo() => copyWith(undo: () => null);

  /// A gravação falhou: a notificação volta para a tela.
  NotificationTriageSession restore(String id) =>
      copyWith(dismissedIds: dismissedIds.difference({id}));

  /// `null` esquece a recusa (não deu certo).
  NotificationTriageSession withDecline(String id, TriageDeclineStage? stage) =>
      copyWith(
        declines: {
          for (final entry in declines.entries)
            if (entry.key != id) entry.key: entry.value,
          id: ?stage,
        },
      );

  /// [undo] é uma função para poder receber `null`.
  NotificationTriageSession copyWith({
    TriageDeckOrder? order,
    bool? unreadOnly,
    Set<String>? openPiles,
    Set<String>? dismissedIds,
    TriageUndo? Function()? undo,
    Map<String, TriageDeclineStage>? declines,
  }) => NotificationTriageSession(
    order: order ?? this.order,
    unreadOnly: unreadOnly ?? this.unreadOnly,
    openPiles: openPiles ?? this.openPiles,
    dismissedIds: dismissedIds ?? this.dismissedIds,
    undo: undo == null ? this.undo : undo(),
    declines: declines ?? this.declines,
  );
}
