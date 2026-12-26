import '../ranking/prediction_ranking_view.dart' show PredictionRankingPhase;
import '../ranking/prediction_ranking_words.dart' show countLabel, pointsLabel;
import 'prediction_duel_reading.dart';
import 'prediction_duel_score.dart';
import 'prediction_duel_source.dart';
import 'prediction_duel_view.dart';

/// A folha "Resultados".
PredictionDuelResults buildDuelResults(
  PredictionDuelReading reading, {
  required bool isCheering,
}) {
  final checked = [
    for (final card in reading.source.decidedCards)
      if (reading.winnerOf(card) case final winner?)
        _checkedOf(reading, card, winner),
  ];
  final summary = _checkedSummaryOf(checked);
  final note = _noteOf(reading, isCheering: isCheering);
  final rank = _rankLabelOf(reading.source);
  return PredictionDuelResults(
    subtitle: checked.isEmpty ? _beforeResultsLabel(reading) : summary,
    rankLabel: rank ?? 'Ver ranking',
    rankSemanticLabel: rank == null
        ? 'Abrir o Ranking'
        : '$rank. Abrir o Ranking',
    live: [for (final card in reading.live) _liveOf(reading, card)],
    waiting: [for (final card in reading.waiting) _waitingOf(reading, card)],
    checked: checked.reversed.toList(),
    checkedSummary: summary,
    trail: [for (final game in checked) game.verdict],
    categories: reading.categoriesOf(reading.source.decidedCards),
    noteTitle: note?.title,
    noteBody: note?.body,
  );
}

// ---------------------------------------------------------------------------
// O cabeçalho
// ---------------------------------------------------------------------------

/// Só com o ranking lido, resultado na conta e eu nele.
String? _rankLabelOf(PredictionDuelSource source) {
  final board = source.board;
  final viewer = board?.viewer;
  if (board == null ||
      viewer == null ||
      board.phase != PredictionRankingPhase.standings) {
    return null;
  }
  return '${pointsLabel(viewer.points)}, '
      '${viewer.rank}º de ${board.places.length}';
}

String _checkedSummaryOf(List<PredictionDuelChecked> checked) {
  int count(PredictionDuelVerdict verdict) =>
      checked.where((game) => game.verdict == verdict).length;
  final hits = count(PredictionDuelVerdict.hit);
  final played = hits + count(PredictionDuelVerdict.miss);
  return played == 0
      ? 'Nenhum palpite conferido'
      : '${countLabel(hits, 'acerto', 'acertos')} em $played';
}

bool _nothingStarted(PredictionDuelSource source) =>
    source.liveCards.isEmpty && source.decidedCards.isEmpty;

String _beforeResultsLabel(PredictionDuelReading reading) {
  final source = reading.source;
  final first = source.openCards.firstOrNull;
  final time = first == null || !_nothingStarted(source)
      ? null
      : reading.clock.labelOf(first.match);
  return time == null
      ? 'Nenhum resultado ainda'
      : 'Primeiro jogo previsto $time';
}

// ---------------------------------------------------------------------------
// O recado da folha fechada
// ---------------------------------------------------------------------------

typedef _Note = ({String title, String? body});

/// Nulo quando a linha de baixo é a dos jogos ao vivo. Torcendo, eles já estão
/// no palco, e a linha conta o que ainda está em jogo.
_Note? _noteOf(PredictionDuelReading reading, {required bool isCheering}) {
  final live = reading.live.length;
  final waiting = reading.waiting.length;
  if (live > 0 && !isCheering) return null;
  if (live == 0 && _nothingStarted(reading.source)) {
    return waiting > 0
        ? (
            title: countLabel(waiting, 'palpite dado', 'palpites dados'),
            body: 'Dá para trocar até cada jogo começar',
          )
        : (title: 'Nenhum jogo começou', body: _peopleLabel(reading.source));
  }
  if (live + waiting > 0) {
    final points = [
      ...reading.live,
      ...reading.waiting,
    ].fold(0, (total, card) => total + reading.worth(card));
    return (
      title: 'Até ${pointsLabel(points)} ainda em jogo para você',
      body: _summingLabel(live: live, waiting: waiting),
    );
  }
  return (
    title: 'Nenhum palpite em jogo agora',
    body: reading.missing.isEmpty
        ? null
        : '${missingPicksLabel(reading.missing.length)} em jogo aberto',
  );
}

/// Quantos JOGOS somam os pontos do título. Diz "jogos" para o número não ser
/// lido como pontos.
String _summingLabel({required int live, required int waiting}) {
  String games(int count) => count == 1 ? '1 jogo' : '$count jogos';
  final waitingVerb = waiting == 1 ? 'vai' : 'vão';
  final parts = [
    if (live > 0) '${games(live)} ao vivo',
    if (waiting > 0)
      '${live > 0 ? waiting : games(waiting)} que $waitingVerb começar',
  ];
  return parts.join(' e ');
}

String? _peopleLabel(PredictionDuelSource source) {
  final people = source.board?.places.length ?? 0;
  if (people == 0) return null;
  return '${countLabel(people, 'pessoa já palpitou', 'pessoas já palpitaram')} '
      'neste torneio';
}

// ---------------------------------------------------------------------------
// As três listas
// ---------------------------------------------------------------------------

PredictionDuelLiveResult _liveOf(
  PredictionDuelReading reading,
  PredictionDuelCard card,
) {
  final mine = reading.pickOf(card)!;
  final score = duelScoreOf(card.match);
  final lead = score.leadOf(mine);
  return PredictionDuelLiveResult(
    matchId: card.match.id,
    lead: lead,
    standingLabel: standingOf(lead),
    shortStanding: shortStandingOf(lead),
    pickedName: reading.name(card, mine),
    myScore: '${score.pointsOf(mine)}-${score.pointsOf(mine.opposite)}',
    courtLabel: reading.where(card),
    phaseLabel: reading.phaseAndCategory(card),
    lines: [
      for (final side in PredictionDuelSide.values)
        PredictionDuelScoreLine(
          name: reading.name(card, side),
          sets: '${score.setsOf(side)}',
          points: '${score.pointsOf(side)}',
          isMine: side == mine,
        ),
    ],
    crowd: reading.crowd(card),
  );
}

PredictionDuelWaiting _waitingOf(
  PredictionDuelReading reading,
  PredictionDuelCard card,
) {
  final mine = reading.pickOf(card)!;
  final name = reading.name(card, mine);
  final time = reading.clock.labelOf(card.match);
  return PredictionDuelWaiting(
    matchId: card.match.id,
    pickedName: name,
    subtitle:
        'Contra ${reading.name(card, mine.opposite)}'
        '${time == null ? '' : ', previsto $time'}',
    semanticLabel: 'Trocar o palpite em $name',
  );
}

PredictionDuelChecked _checkedOf(
  PredictionDuelReading reading,
  PredictionDuelCard card,
  PredictionDuelSide winner,
) {
  final mine = reading.pickOf(card);
  final verdict = mine == null
      ? PredictionDuelVerdict.noPick
      : mine == winner
      ? PredictionDuelVerdict.hit
      : PredictionDuelVerdict.miss;
  return PredictionDuelChecked(
    matchId: card.match.id,
    categoryId: card.match.categoryId,
    name: reading.name(card, mine ?? winner),
    resultLine: _resultLineOf(reading, card, mine ?? winner, winner),
    detailLine: [
      reading.phase(card),
      if (mine == null) 'você não palpitou' else ?reading.crowd(card)?.label,
    ].join(', '),
    verdict: verdict,
    verdictLabel: switch (verdict) {
      PredictionDuelVerdict.hit => 'Você acertou',
      PredictionDuelVerdict.miss => 'Você errou',
      PredictionDuelVerdict.noPick => 'Sem palpite',
    },
    pointsLabel: switch (verdict) {
      PredictionDuelVerdict.hit => '+${reading.worth(card)}',
      PredictionDuelVerdict.miss => '0',
      PredictionDuelVerdict.noPick => '',
    },
  );
}

/// "Venceram Davi e Ravi, 2 a 0" ou "Perderam para Davi e Ravi, 2 a 1": o
/// sujeito é [side], que está na linha de cima.
String _resultLineOf(
  PredictionDuelReading reading,
  PredictionDuelCard card,
  PredictionDuelSide side,
  PredictionDuelSide winner,
) {
  final isSolo = reading.roster(card, side).isSolo;
  final verb = side == winner
      ? (isSolo ? 'Venceu' : 'Venceram')
      : (isSolo ? 'Perdeu para' : 'Perderam para');
  final score = duelFinalScoreOf(card.match, winner);
  return '$verb ${reading.name(card, side.opposite)}'
      '${score.isEmpty ? '' : ', $score'}';
}
