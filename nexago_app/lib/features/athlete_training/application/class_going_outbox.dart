import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/class_presence.dart';
import '../infrastructure/class_presence_repository.dart';

/// Segura o "Vou" por alguns segundos para dar tempo de desfazer: o servidor
/// não tem como voltar uma aula para "sem resposta".
///
/// Quem sai da tela, responde outra aula ou abre outra ação não perde a
/// resposta: ela segue na hora ([flush], [close]).
class ClassGoingOutbox extends ChangeNotifier {
  ClassGoingOutbox({
    required this.send,
    required this.refresh,
    required this.onFailure,
  });

  /// Envia o "Vou" de uma aula.
  final Future<ClassRsvpResult> Function(String sessionId) send;

  /// Busca a agenda de novo; a resposta otimista cai quando ela chega.
  final Future<void> Function() refresh;

  /// [failed] de [total] não foram, com a mensagem da primeira.
  final void Function(String message, int failed, int total) onFailure;

  static const Duration defaultHold = Duration(seconds: 5);

  Timer? _timer;
  Set<String> _held = const {};
  Set<String> _sending = const {};
  Set<Future<void>> _inFlight = const {};
  bool _isClosed = false;

  /// As aulas que já aparecem como "Vou".
  Set<String> get going => {..._held, ..._sending};
  bool get canUndo => _held.isNotEmpty;

  void add(Iterable<String> sessionIds, {Duration hold = defaultHold}) {
    unawaited(flush());
    _held = Set.unmodifiable(sessionIds);
    _timer = Timer(hold, () => unawaited(flush()));
    _notify();
  }

  void undo() {
    _timer?.cancel();
    _held = const {};
    _notify();
  }

  /// Manda já o que estava esperando e termina quando o servidor respondeu a
  /// tudo que estava a caminho. Um envio lento não segura os outros.
  Future<void> flush() {
    _timer?.cancel();
    final ids = _held;
    if (ids.isNotEmpty) {
      _held = const {};
      _sending = {..._sending, ...ids};
      _notify();
      final delivery = _deliver(ids);
      _inFlight = {..._inFlight, delivery};
      unawaited(
        delivery.whenComplete(
          () => _inFlight = _inFlight.difference({delivery}),
        ),
      );
    }
    return Future.wait(_inFlight);
  }

  Future<void> _deliver(Set<String> ids) async {
    final errors = {
      for (final (id, error) in await Future.wait(
        ids.map((id) async => (id, await _sendOne(id))),
      ))
        id: ?error,
    };
    if (errors.isNotEmpty) {
      _drop(errors.keys.toSet());
      onFailure(errors.values.first, errors.length, ids.length);
    }
    // A próxima resposta não espera a agenda voltar.
    unawaited(_settle(ids.difference(errors.keys.toSet())));
  }

  Future<void> _settle(Set<String> sent) async {
    try {
      await refresh();
    } on Exception {
      // Foi, só não deu para reler a agenda: continua como "Vou".
      return;
    }
    _drop(sent);
  }

  /// Outra resposta tomou o lugar do "Vou" desta aula.
  void forget(String sessionId) => _drop({sessionId});

  void _drop(Set<String> ids) {
    _sending = _sending.difference(ids);
    _notify();
  }

  /// A mensagem do erro, ou `null` se foi.
  Future<String?> _sendOne(String id) async {
    try {
      await send(id);
      return null;
    } on ClassPresenceException catch (e) {
      return e.message;
    } on Exception {
      return 'Não foi possível enviar sua resposta. Tente novamente.';
    }
  }

  void _notify() {
    if (!_isClosed) notifyListeners();
  }

  /// Fecha a tela sem perder a resposta que ainda esperava.
  void close() {
    _isClosed = true;
    unawaited(flush());
    dispose();
  }
}
