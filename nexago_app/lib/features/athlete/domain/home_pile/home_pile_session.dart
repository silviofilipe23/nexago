import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/auth/auth_providers.dart';
import 'home_pile_card.dart';

/// O gesto num cartão, com o pé em que o assunto estava na hora.
typedef HomePileMark = ({String id, String situation});

/// O que o atleta fez com a pilha desde que abriu o app. Imutável e só em
/// memória: reabrir o app traz tudo de volta.
@immutable
class HomePileSession {
  const HomePileSession({
    this.front = const [],
    this.deferred = const [],
    this.acknowledged = const [],
  });

  /// Trazidos para a frente, o mais recente primeiro.
  final List<String> front;

  /// "Depois", na ordem em que foram adiados.
  final List<HomePileMark> deferred;

  /// Dados como cientes.
  final List<HomePileMark> acknowledged;

  /// "Depois": vai para o fim da pilha.
  HomePileSession defer(HomePileCard card) => HomePileSession(
    front: _withoutId(front, card.id),
    deferred: [..._withoutMark(deferred, card.id), _markOf(card)],
    acknowledged: acknowledged,
  );

  /// Ciente: sai da pilha e vira linha em "Próximos".
  HomePileSession acknowledge(HomePileCard card) => HomePileSession(
    front: _withoutId(front, card.id),
    deferred: _withoutMark(deferred, card.id),
    acknowledged: [..._withoutMark(acknowledged, card.id), _markOf(card)],
  );

  /// Traz para a frente; também desfaz o "Depois" e o ciente.
  HomePileSession bringToFront(String id) => HomePileSession(
    front: [id, ..._withoutId(front, id)],
    deferred: _withoutMark(deferred, id),
    acknowledged: _withoutMark(acknowledged, id),
  );

  @override
  bool operator ==(Object other) =>
      other is HomePileSession &&
      listEquals(other.front, front) &&
      listEquals(other.deferred, deferred) &&
      listEquals(other.acknowledged, acknowledged);

  @override
  int get hashCode => Object.hash(
    Object.hashAll(front),
    Object.hashAll(deferred),
    Object.hashAll(acknowledged),
  );
}

HomePileMark _markOf(HomePileCard card) =>
    (id: card.id, situation: card.situation);

List<String> _withoutId(List<String> ids, String id) => [
  for (final other in ids)
    if (other != id) other,
];

List<HomePileMark> _withoutMark(List<HomePileMark> marks, String id) => [
  for (final mark in marks)
    if (mark.id != id) mark,
];

/// Estado de sessão da pilha. Nada em disco, nada no servidor; zera na troca
/// de conta.
final homePileSessionProvider =
    NotifierProvider<HomePileSessionNotifier, HomePileSession>(
      HomePileSessionNotifier.new,
    );

class HomePileSessionNotifier extends Notifier<HomePileSession> {
  @override
  HomePileSession build() {
    ref.watch(authProvider.select((user) => user.valueOrNull?.uid));
    return const HomePileSession();
  }

  void defer(HomePileCard card) => state = state.defer(card);

  void acknowledge(HomePileCard card) => state = state.acknowledge(card);

  void bringToFront(String id) => state = state.bringToFront(id);

  void clear() => state = const HomePileSession();
}
