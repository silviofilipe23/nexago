import 'package:flutter/foundation.dart';

import '../tournament_predictions_logic.dart' show canPredictMatch;
import 'prediction_duel_source.dart';

/// Onde o atleta está no palco. Imutável: cada transição devolve a sessão nova,
/// ou a mesma quando nada muda.
///
/// A ordem da fila é fixada na chegada (o que falta primeiro, depois o que
/// começa primeiro) e palpitar não a mexe. O jogo em cena é guardado pelo id:
/// as partidas são um stream, e um índice apontaria para outro jogo.
@immutable
class PredictionDuelSession {
  const PredictionDuelSession._({
    required this.order,
    this.currentId,
    this.categoryId = '',
    this.isCheering = false,
    this.lastPickedId,
  });

  factory PredictionDuelSession.start(
    PredictionDuelSource source,
    Map<String, String> picks,
  ) {
    final open = source.openCards;
    return PredictionDuelSession._(
      order: List.unmodifiable([
        for (final missing in [true, false])
          for (final card in open)
            if (isDuelMissing(card, picks) == missing) card.match.id,
      ]),
    ).synced(source, picks);
  }

  /// Todos os jogos que já passaram pela fila. Só cresce no fim: quem sai fica
  /// guardado para se achar o vizinho dele.
  final List<String> order;

  /// Nulo com o palco vazio.
  final String? currentId;

  /// Vazio = todas.
  final String categoryId;

  /// Torcendo: os jogos ao vivo em que palpitei também estão na fila.
  final bool isCheering;

  /// De onde o palco avançou sozinho, para o "Você foi de…".
  final String? lastPickedId;

  /// A fila do palco, na ordem fixada.
  List<PredictionDuelCard> queue(
    PredictionDuelSource source,
    Map<String, String> picks,
  ) => [
    for (final id in order)
      if (source.cardsById[id] case final card?)
        if (_isOnStage(card, picks) &&
            (categoryId.isEmpty || card.match.categoryId == categoryId))
          card,
  ];

  bool _isOnStage(PredictionDuelCard card, Map<String, String> picks) =>
      canPredictMatch(card.match) ||
      (isCheering &&
          card.match.isInProgress &&
          duelPickOf(card.match, picks) != null);

  /// Segmento, arrasto lateral, lista ou "Trocar". Fora da categoria filtrada,
  /// o filtro cai para o jogo poder aparecer.
  PredictionDuelSession goTo(
    PredictionDuelSource source,
    Map<String, String> picks,
    String matchId,
  ) {
    bool holds(PredictionDuelSession session) =>
        session.queue(source, picks).any((card) => card.match.id == matchId);
    if (holds(this)) return _at(matchId);
    final everything = _with(categoryId: '');
    return holds(everything) ? everything._at(matchId) : this;
  }

  /// Dá a volta no fim da fila.
  PredictionDuelSession next(
    PredictionDuelSource source,
    Map<String, String> picks,
  ) {
    final queue = this.queue(source, picks);
    if (queue.isEmpty) return this;
    return _at(queue[(_indexIn(queue) + 1) % queue.length].match.id);
  }

  /// Para no primeiro.
  PredictionDuelSession previous(
    PredictionDuelSource source,
    Map<String, String> picks,
  ) {
    final queue = this.queue(source, picks);
    final index = _indexIn(queue);
    return index <= 0 ? this : _at(queue[index - 1].match.id);
  }

  /// O avanço sozinho, um instante depois de um palpite novo: vai ao próximo
  /// sem palpite, dando a volta. Com a categoria em dia, segue nas outras.
  ///
  /// Não faz nada se o palco já saiu de [pickedMatchId] ou se nada falta.
  PredictionDuelSession advancedAfterPick(
    PredictionDuelSource source,
    Map<String, String> picks, {
    required String pickedMatchId,
  }) {
    if (currentId != pickedMatchId) return this;
    for (final session in [this, _with(categoryId: '')]) {
      final queue = session.queue(source, picks);
      final here = session._indexIn(queue) + 1;
      final target = [
        ...queue.skip(here),
        ...queue.take(here),
      ].where((card) => isDuelMissing(card, picks)).firstOrNull;
      if (target != null) {
        return session
            ._at(target.match.id)
            ._with(lastPickedId: () => pickedMatchId);
      }
    }
    return this;
  }

  /// Vai ao primeiro jogo da categoria que ainda espera palpite.
  PredictionDuelSession filteredBy(
    PredictionDuelSource source,
    Map<String, String> picks,
    String categoryId,
  ) {
    final filtered = _with(categoryId: categoryId.trim());
    final queue = filtered.queue(source, picks);
    if (queue.isEmpty) return this;
    final target = queue.firstWhere(
      (card) => isDuelMissing(card, picks),
      orElse: () => queue.first,
    );
    return filtered._at(target.match.id);
  }

  /// O botão único do pé, com tudo palpitado: os jogos ao vivo em que palpitei
  /// e depois os abertos, por horário.
  PredictionDuelSession cheer(
    PredictionDuelSource source,
    Map<String, String> picks,
  ) => PredictionDuelSession._(
    order: List.unmodifiable([
      for (final card in source.liveCards)
        if (duelPickOf(card.match, picks) != null) card.match.id,
      for (final card in source.openCards) card.match.id,
    ]),
    isCheering: true,
  ).synced(source, picks);

  /// Acerta a sessão com dados novos: jogo que a chave definiu entra no fim, e
  /// o jogo em cena que saiu da fila cede o lugar ao vizinho. Devolve a mesma
  /// sessão quando nada mudou.
  PredictionDuelSession synced(
    PredictionDuelSource source,
    Map<String, String> picks,
  ) {
    var session = this;
    final known = order.toSet();
    final entering = [
      for (final card in source.liveCards)
        if (duelPickOf(card.match, picks) != null) card.match.id,
      for (final card in source.openCards) card.match.id,
    ].where((id) => !known.contains(id)).toList();
    if (entering.isNotEmpty) {
      session = session._with(
        order: List.unmodifiable([...order, ...entering]),
      );
    }
    var queue = session.queue(source, picks);
    if (queue.isEmpty && session.categoryId.isNotEmpty) {
      session = session._with(categoryId: '');
      queue = session.queue(source, picks);
    }
    if (queue.isEmpty && !session.isCheering) {
      // Nada mais a palpitar: se há jogo meu ao vivo, o palco é dele.
      final cheering = session._with(isCheering: true);
      final live = cheering.queue(source, picks);
      if (live.isNotEmpty) {
        session = cheering;
        queue = live;
      }
    }
    return session._settledIn(queue, picks);
  }

  PredictionDuelSession _settledIn(
    List<PredictionDuelCard> queue,
    Map<String, String> picks,
  ) {
    final ids = {for (final card in queue) card.match.id};
    final current = ids.contains(currentId) ? currentId : _neighborIn(ids);
    final canUndo = queue.any(
      (card) =>
          card.match.id == lastPickedId &&
          canPredictMatch(card.match) &&
          duelPickOf(card.match, picks) != null,
    );
    final last = canUndo ? lastPickedId : null;
    if (current == currentId && last == lastPickedId) return this;
    return _with(currentId: () => current, lastPickedId: () => last);
  }

  /// O primeiro da fila depois do jogo que saiu; não havendo, o de antes.
  String? _neighborIn(Set<String> ids) {
    final from = currentId == null ? -1 : order.indexOf(currentId!);
    if (from < 0) return order.where(ids.contains).firstOrNull;
    return order.skip(from + 1).where(ids.contains).firstOrNull ??
        order.take(from).where(ids.contains).lastOrNull;
  }

  int _indexIn(List<PredictionDuelCard> queue) =>
      queue.indexWhere((card) => card.match.id == currentId);

  PredictionDuelSession _at(String matchId) =>
      _with(currentId: () => matchId, lastPickedId: () => null);

  PredictionDuelSession _with({
    List<String>? order,
    ValueGetter<String?>? currentId,
    String? categoryId,
    bool? isCheering,
    ValueGetter<String?>? lastPickedId,
  }) => PredictionDuelSession._(
    order: order ?? this.order,
    currentId: currentId == null ? this.currentId : currentId(),
    categoryId: categoryId ?? this.categoryId,
    isCheering: isCheering ?? this.isCheering,
    lastPickedId: lastPickedId == null ? this.lastPickedId : lastPickedId(),
  );
}
