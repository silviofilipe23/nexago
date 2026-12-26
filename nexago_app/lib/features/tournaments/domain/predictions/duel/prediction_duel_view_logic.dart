import '../ranking/prediction_ranking_words.dart' show countLabel;
import 'prediction_duel_queue_logic.dart';
import 'prediction_duel_reading.dart';
import 'prediction_duel_results_logic.dart';
import 'prediction_duel_score.dart';
import 'prediction_duel_segments_logic.dart';
import 'prediction_duel_session.dart';
import 'prediction_duel_source.dart';
import 'prediction_duel_view.dart';

/// Monta a seção "Meus palpites".
///
/// [picks] é o rascunho do aparelho (partida → equipe). A sessão é acertada com
/// os dados antes de desenhar, então uma sessão atrasada em relação ao stream
/// nunca aponta para um jogo que já saiu.
PredictionDuelView buildPredictionDuelView({
  required PredictionDuelSource source,
  required Map<String, String> picks,
  required PredictionDuelSession session,
}) {
  final synced = session.synced(source, picks);
  final reading = PredictionDuelReading(source, picks);
  final queue = synced.queue(source, picks);
  final currentIndex = queue.isEmpty
      ? 0
      : queue.indexWhere((card) => card.match.id == synced.currentId);
  final games = [for (final card in queue) _gameOf(reading, card)];
  final current = queue.isEmpty ? null : queue[currentIndex];
  return PredictionDuelView(
    header: _headerOf(reading, synced, queue, current),
    segments: buildDuelSegments(reading, queue, currentIndex: currentIndex),
    games: games,
    currentIndex: currentIndex,
    footer: current == null
        ? _emptyFooter
        : _footerOf(reading, synced, current, canGoBack: currentIndex > 0),
    results: buildDuelResults(reading, isCheering: synced.isCheering),
    queueList: buildDuelQueueList(reading, synced),
    showHint: source.openCards.isNotEmpty && !reading.hasAnyPick,
    emptyStage: current == null ? _emptyStageOf(source) : null,
  );
}

// ---------------------------------------------------------------------------
// A quadra
// ---------------------------------------------------------------------------

PredictionDuelGame _gameOf(
  PredictionDuelReading reading,
  PredictionDuelCard card,
) {
  final phase = reading.phaseAndCategory(card);
  return PredictionDuelGame(
    matchId: card.match.id,
    phaseLabel: phase,
    whereLabel: reading.where(card),
    sideA: _teamOf(reading, card, PredictionDuelSide.a),
    sideB: _teamOf(reading, card, PredictionDuelSide.b),
    pick: reading.pickOf(card),
    isLive: card.match.isInProgress,
    isFinal: reading.isFinal(card),
    points: reading.worth(card),
    semanticLabel: '$phase, ${reading.versus(card)}',
  );
}

PredictionDuelTeam _teamOf(
  PredictionDuelReading reading,
  PredictionDuelCard card,
  PredictionDuelSide side,
) {
  final match = card.match;
  final roster = reading.roster(card, side);
  final score = match.isInProgress ? duelScoreOf(match) : null;
  final action = score != null
      ? 'Travado, '
      : reading.pickOf(card) == side
      ? 'Seu palpite, '
      : 'Palpitar em ';
  return PredictionDuelTeam(
    teamId: (side == PredictionDuelSide.a ? match.teamAId : match.teamBId)
        .trim(),
    name: roster.name,
    athletes: roster.athletes,
    points: score == null ? '' : '${score.pointsOf(side)}',
    setsLabel: score == null
        ? ''
        : countLabel(score.setsOf(side), 'set', 'sets'),
    semanticLabel: '$action${roster.name}',
  );
}

// ---------------------------------------------------------------------------
// O alto
// ---------------------------------------------------------------------------

PredictionDuelHeader _headerOf(
  PredictionDuelReading reading,
  PredictionDuelSession session,
  List<PredictionDuelCard> queue,
  PredictionDuelCard? current,
) {
  final category = session.categoryId.isEmpty
      ? ''
      : reading.categoryName(session.categoryId);
  return PredictionDuelHeader(
    title: _titleOf(reading, session, current),
    scopeLabel: category.isNotEmpty
        ? category
        : session.isCheering || queue.isEmpty
        ? 'Ver todos'
        : queue.length == 1
        ? 'Ver o jogo'
        : 'Ver os ${queue.length}',
    scopeSemanticLabel:
        'Ver todos os jogos abertos'
        '${category.isEmpty ? '' : ', filtrando $category'}',
  );
}

String _titleOf(
  PredictionDuelReading reading,
  PredictionDuelSession session,
  PredictionDuelCard? current,
) {
  if (current == null) return 'Meus palpites';
  final missing = reading.missingIn(session.categoryId).length;
  if (missing > 0) return missingPicksLabel(missing);
  if (current.match.isInProgress) return 'Agora é torcer';
  return reading.missing.isEmpty ? 'Tudo palpitado' : 'Categoria em dia';
}

// ---------------------------------------------------------------------------
// O pé
// ---------------------------------------------------------------------------

/// O palco vazio não mostra o pé.
const _emptyFooter = PredictionDuelFooter(
  title: '',
  subtitle: '',
  canGoBack: false,
  nextLabel: '',
  nextSemanticLabel: '',
);

PredictionDuelFooter _footerOf(
  PredictionDuelReading reading,
  PredictionDuelSession session,
  PredictionDuelCard card, {
  required bool canGoBack,
}) {
  final hasPick = reading.pickOf(card) != null;
  final message = _messageOf(reading, card);
  // Palpitado este jogo, o recado passa a ser dele.
  final undoCard = hasPick
      ? null
      : reading.source.cardsById[session.lastPickedId];
  final undoSide = undoCard == null ? null : reading.pickOf(undoCard);
  final undoName = undoCard == null || undoSide == null
      ? null
      : reading.name(undoCard, undoSide);
  return PredictionDuelFooter(
    title: message.title,
    subtitle: message.subtitle,
    lead: message.lead,
    undoLabel: undoName == null ? null : 'Você foi de $undoName',
    undoMatchId: undoName == null ? null : undoCard?.match.id,
    undoSemanticLabel: undoName == null
        ? null
        : 'Trocar o palpite em $undoName',
    canGoBack: canGoBack,
    nextLabel: hasPick ? '' : 'Pular',
    nextSemanticLabel: hasPick
        ? 'Próximo jogo'
        : 'Pular este jogo sem palpitar',
    finishLabel: session.isCheering || reading.missing.isNotEmpty
        ? null
        : _finishLabelOf(reading),
  );
}

({String title, String subtitle, PredictionDuelLead? lead}) _messageOf(
  PredictionDuelReading reading,
  PredictionDuelCard card,
) {
  const lock = 'Trava quando o jogo começar';
  final pick = reading.pickOf(card);
  if (pick != null && card.match.isInProgress) {
    final lead = duelScoreOf(card.match).leadOf(pick);
    return (
      title: standingOf(lead),
      subtitle: reading.crowd(card)?.label ?? 'Travou quando o jogo começou',
      lead: lead,
    );
  }
  if (pick != null) {
    return (
      title: 'Palpite gravado',
      subtitle: 'Toque no outro lado para trocar',
      lead: null,
    );
  }
  if (reading.isFinal(card)) {
    return (title: 'Quem leva o título?', subtitle: lock, lead: null);
  }
  return (
    title: 'Toque em quem vence',
    subtitle: reading.hasAnyPick ? lock : 'Se acertar, você ganha 1 ponto',
    lead: null,
  );
}

String _finishLabelOf(PredictionDuelReading reading) {
  final live = reading.live.length;
  if (live > 0) {
    return live == 1 ? 'Torcer no jogo ao vivo' : 'Torcer nos $live ao vivo';
  }
  final open = reading.source.openCards.length;
  return open == 1 ? 'Rever meu palpite' : 'Rever meus $open palpites';
}

// ---------------------------------------------------------------------------
// Palco vazio
// ---------------------------------------------------------------------------

PredictionDuelEmptyStage _emptyStageOf(PredictionDuelSource source) {
  final all = source.allMatches;
  if (all.isNotEmpty && all.every((match) => match.isKingOfBeach)) {
    return const PredictionDuelEmptyStage(
      title: 'Sem palpites neste torneio',
      body: 'No Rei e Rainha da Praia as duplas mudam a cada jogo.',
    );
  }
  final isOver =
      source.decidedCards.isNotEmpty &&
      all.every((match) => match.isCompleted || match.isCanceled);
  return isOver
      ? const PredictionDuelEmptyStage(
          title: 'Palpites encerrados',
          body:
              'Todos os jogos terminaram. Confira em Resultados como você '
              'foi.',
        )
      : const PredictionDuelEmptyStage(
          title: 'Nenhum jogo aberto',
          body: 'O próximo aparece aqui quando a chave definir os dois lados.',
        );
}
