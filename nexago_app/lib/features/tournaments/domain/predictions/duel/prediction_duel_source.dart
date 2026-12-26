import 'package:flutter/foundation.dart';

import '../../tournament_detail_model.dart';
import '../../tournament_match.dart';
import '../../tournament_match_card_view_model.dart';
import '../../tournament_match_display.dart' show playedAtForMatch;
import '../ranking/prediction_ranking_board.dart';
import '../tournament_predictions_logic.dart';
import 'prediction_duel_view.dart';

typedef PredictionDuelCard = TournamentMatchCardViewModel;

/// Os dados crus da seção "Meus palpites", já cruzados.
///
/// Não traz o palpite de quem olha: ele é o rascunho do aparelho, que chega à
/// parte em `buildPredictionDuelView`.
@immutable
class PredictionDuelSource {
  PredictionDuelSource({
    required List<PredictionDuelCard> allCards,
    this.tournament,
    this.board,
    this.viewerId = '',
  }) : cards = List.unmodifiable(predictableMatchCards(allCards)),
       allMatches = List.unmodifiable([
         for (final card in allCards) card.match,
       ]);

  /// Só as partidas palpitáveis, começadas ou não.
  final List<PredictionDuelCard> cards;

  /// Todas as partidas: a fase de uma sai da distância às outras.
  final List<TournamentMatch> allMatches;
  final TournamentDetail? tournament;

  /// Nulo enquanto o ranking não chegou ou quando a leitura dele falhou.
  final PredictionRankingBoard? board;

  /// Vazio para quem não entrou na conta.
  final String viewerId;

  /// Ainda aceitam palpite, por horário.
  late final List<PredictionDuelCard> openCards = List.unmodifiable(
    cards.where((card) => canPredictMatch(card.match)).toList()
      ..sort(_bySchedule),
  );

  /// Em andamento, por horário.
  late final List<PredictionDuelCard> liveCards = List.unmodifiable(
    cards.where((card) => card.match.isInProgress).toList()..sort(_bySchedule),
  );

  /// Com vencedor, na ordem em que terminaram.
  late final List<PredictionDuelCard> decidedCards = List.unmodifiable(
    cards.where((card) => isDecidedMatch(card.match)).toList()..sort(_byPlayed),
  );

  late final Map<String, PredictionDuelCard> cardsById = Map.unmodifiable({
    for (final card in cards) card.match.id: card,
  });
}

/// O lado em que palpitei. Palpite numa equipe que saiu da partida não conta:
/// o jogo volta a esperar palpite.
PredictionDuelSide? duelPickOf(
  TournamentMatch match,
  Map<String, String> picks,
) => duelSideOfTeam(match, picks[match.id]);

PredictionDuelSide? duelSideOfTeam(TournamentMatch match, String? teamId) =>
    switch (match.sideOfTeam(teamId ?? '')) {
      'A' => PredictionDuelSide.a,
      'B' => PredictionDuelSide.b,
      _ => null,
    };

/// Jogo aberto em que ainda não palpitei.
bool isDuelMissing(PredictionDuelCard card, Map<String, String> picks) =>
    canPredictMatch(card.match) && duelPickOf(card.match, picks) == null;

int _bySchedule(PredictionDuelCard a, PredictionDuelCard b) =>
    _compareAt(a, b, a.match.scheduleTime, b.match.scheduleTime);

int _byPlayed(PredictionDuelCard a, PredictionDuelCard b) =>
    _compareAt(a, b, playedAtForMatch(a.match), playedAtForMatch(b.match));

/// Sem horário vai para o fim. `matchNumber` só é único dentro da categoria, e
/// `List.sort` não é estável: daí os desempates até o id.
int _compareAt(
  PredictionDuelCard a,
  PredictionDuelCard b,
  DateTime? atA,
  DateTime? atB,
) {
  if (atA == null && atB != null) return 1;
  if (atA != null && atB == null) return -1;
  final byTime = atA == null || atB == null ? 0 : atA.compareTo(atB);
  if (byTime != 0) return byTime;
  final byNumber = a.match.matchNumber.compareTo(b.match.matchNumber);
  if (byNumber != 0) return byNumber;
  final byCategory = a.match.categoryId.compareTo(b.match.categoryId);
  return byCategory != 0 ? byCategory : a.match.id.compareTo(b.match.id);
}
