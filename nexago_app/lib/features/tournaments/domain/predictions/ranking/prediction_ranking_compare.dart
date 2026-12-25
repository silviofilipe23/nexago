import 'package:flutter/foundation.dart';

import '../../tournament_match.dart';
import '../../tournament_match_card_view_model.dart';
import 'prediction_ranking_board.dart';
import 'prediction_ranking_view.dart';

/// A comparação dos palpites de quem olha com os de outra pessoa.
@immutable
class PredictionComparison {
  const PredictionComparison({
    required this.tabs,
    required this.inCommon,
    required this.started,
  });

  /// Vazio quando a outra pessoa não palpitou em nenhuma partida travada.
  final List<PredictionCompareTab> tabs;

  /// Partidas travadas em que os dois palpitaram.
  final int inCommon;

  /// Todas as partidas travadas, com ou sem palpite.
  final int started;

  /// O primeiro recorte com algum jogo.
  int get initialTab {
    final index = tabs.indexWhere((tab) => tab.count > 0);
    return index < 0 ? 0 : index;
  }
}

/// Uma partida e o palpite de cada um (nulo = não palpitou).
@immutable
class _Pair {
  const _Pair(this.card, {this.mine, this.theirs});

  final TournamentMatchCardViewModel card;
  final String? mine;
  final String? theirs;

  TournamentMatch get match => card.match;
  bool get bothPicked => mine != null && theirs != null;
  bool get agree => bothPicked && mine == theirs;
  bool get onlyOne => (mine == null) != (theirs == null);
  bool get viewerHit => _isHit(match, mine);
  bool get otherHit => _isHit(match, theirs);
}

bool _isHit(TournamentMatch match, String? pick) =>
    pick != null && isDecidedMatch(match) && pick == match.winnerId?.trim();

/// Palpite de partida aberta nunca entra: mostrá-lo entregaria a escolha da
/// outra pessoa enquanto ainda dá para copiar. Cancelada não decide nada.
bool _isComparable(TournamentMatch match) =>
    match.isInProgress || match.isCompleted;

PredictionComparison comparePredictions(
  PredictionRankingBoard board,
  PredictionPlace other,
) {
  final pairs = _pairsOf(board, other);
  return PredictionComparison(
    tabs: pairs.any((p) => p.theirs != null)
        ? _tabsOf(board, other, pairs)
        : const [],
    inCommon: pairs.where((p) => p.bothPicked).length,
    started: pairs.length,
  );
}

List<_Pair> _pairsOf(PredictionRankingBoard board, PredictionPlace other) => [
  for (final card in board.cards)
    if (_isComparable(card.match))
      _Pair(
        card,
        mine: board.viewer?.pickFor(card.match.id),
        theirs: other.pickFor(card.match.id),
      ),
];

/// Sem palpite de quem olha, "diferentes" e "iguais" não existem.
List<PredictionCompareTab> _tabsOf(
  PredictionRankingBoard board,
  PredictionPlace other,
  List<_Pair> pairs,
) {
  final viewerPlays = board.viewer?.picks.isNotEmpty ?? false;
  return [
    for (final kind in PredictionCompareTabKind.values)
      if (viewerPlays || kind == PredictionCompareTabKind.onlyOne)
        _tabOf(
          board,
          other,
          kind,
          pairs.where((pair) => _belongsTo(kind, pair)).toList(),
          viewerPlays: viewerPlays,
        ),
  ];
}

bool _belongsTo(PredictionCompareTabKind kind, _Pair pair) => switch (kind) {
  PredictionCompareTabKind.differ => pair.bothPicked && !pair.agree,
  PredictionCompareTabKind.same => pair.agree,
  PredictionCompareTabKind.onlyOne => pair.onlyOne,
};

PredictionCompareTab _tabOf(
  PredictionRankingBoard board,
  PredictionPlace other,
  PredictionCompareTabKind kind,
  List<_Pair> group, {
  required bool viewerPlays,
}) => PredictionCompareTab(
  kind: kind,
  count: group.length,
  label: _tabLabel(kind, group.length),
  summary: _summaryOf(
    kind,
    group,
    other.person.firstName,
    viewerPlays: viewerPlays,
  ),
  games: [for (final pair in group) _gameOf(board, pair, other)],
);

String _tabLabel(PredictionCompareTabKind kind, int count) => switch (kind) {
  PredictionCompareTabKind.differ => count == 1 ? 'diferente' : 'diferentes',
  PredictionCompareTabKind.same => count == 1 ? 'igual' : 'iguais',
  PredictionCompareTabKind.onlyOne => 'só um deu',
};

String _summaryOf(
  PredictionCompareTabKind kind,
  List<_Pair> group,
  String otherName, {
  required bool viewerPlays,
}) {
  if (group.isEmpty) return 'Nenhum jogo aqui.';
  final live = group.where((p) => p.match.isInProgress).length;
  final viewerHits = group.where((p) => p.viewerHit).length;
  final liveLabel = live == 1 ? '1 está ao vivo' : '$live estão ao vivo';

  if (kind == PredictionCompareTabKind.same) {
    final decided = group.where((p) => isDecidedMatch(p.match)).length;
    final misses = decided - viewerHits;
    return live == 0
        ? 'Vocês acertaram $viewerHits e erraram $misses.'
        : 'Vocês acertaram $viewerHits, erraram $misses e $liveLabel.';
  }
  final otherHits = group.where((p) => p.otherHit).length;
  return [
    if (viewerPlays)
      'Você acertou $viewerHits, $otherName acertou $otherHits.'
    else
      '$otherName acertou $otherHits.',
    if (live > 0) '$liveLabel.',
  ].join(' ');
}

PredictionCompareGame _gameOf(
  PredictionRankingBoard board,
  _Pair pair,
  PredictionPlace other,
) => _buildGame(
  board,
  pair,
  outcome: pair.match.isInProgress
      ? 'Ao vivo'
      : _verdictOf(pair, other.person.firstName),
);

/// Vazio em partida encerrada sem vencedor gravado.
String _verdictOf(_Pair pair, String otherName) {
  if (!isDecidedMatch(pair.match)) return '';
  if (pair.viewerHit && pair.otherHit) return 'Os dois acertaram';
  if (pair.viewerHit) return 'Você acertou';
  if (pair.otherHit) return '$otherName acertou';
  if (pair.bothPicked) return 'Os dois erraram';
  return pair.mine != null ? 'Você errou' : '$otherName errou';
}

/// Os palpites de quem olha em partidas sem resultado, ao vivo primeiro. As
/// abertas entram: são dele, então não há o que esconder.
List<PredictionCompareGame> pendingGamesOf(
  PredictionRankingBoard board,
  PredictionPlace viewer,
) {
  final pending = [
    for (final card in board.cards)
      if (!isDecidedMatch(card.match) && !card.match.isCanceled)
        if (viewer.pickFor(card.match.id) case final pick?)
          _Pair(card, mine: pick),
  ];
  return [
    for (final live in [true, false])
      for (final pair in pending)
        if (pair.match.isInProgress == live)
          _buildGame(board, pair, outcome: _pendingOutcome(pair.match)),
  ];
}

String _pendingOutcome(TournamentMatch match) {
  if (match.isInProgress) return 'Ao vivo';
  return match.isCompleted ? '' : 'Não começou';
}

PredictionCompareGame _buildGame(
  PredictionRankingBoard board,
  _Pair pair, {
  required String outcome,
}) {
  final match = pair.match;
  PredictionCompareSide side(String teamId, String name, String letter) {
    final winner = isDecidedMatch(match) ? match.winnerSide : null;
    return PredictionCompareSide(
      name: name,
      won: winner == letter,
      lost: winner != null && winner != letter,
      pickedByViewer: pair.mine == teamId.trim(),
      pickedByOther: pair.theirs == teamId.trim(),
    );
  }

  return PredictionCompareGame(
    matchId: match.id,
    whereLabel: board.whereLabel(match),
    outcomeLabel: outcome,
    isLive: match.isInProgress,
    sides: [
      side(match.teamAId, pair.card.teamA.displayName, 'A'),
      side(match.teamBId, pair.card.teamB.displayName, 'B'),
    ],
  );
}
