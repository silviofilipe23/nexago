import '../../podium/podium_match_reading.dart' show podiumPhaseOf;
import '../../tournament_match.dart';
import '../../tournament_match_display.dart' show formatCourtLabelForCard;
import '../../../../../core/profiles/app_user_profile.dart'
    show looksLikeFirestoreUid;
import '../ranking/prediction_ranking_words.dart' show countLabel;
import '../ranking/prediction_scoring.dart';
import '../tournament_predictions_logic.dart';
import 'prediction_duel_clock.dart';
import 'prediction_duel_score.dart';
import 'prediction_duel_source.dart';
import 'prediction_duel_teams.dart';
import 'prediction_duel_view.dart';

/// Uma leitura dos dados com o meu rascunho: as respostas que o palco, a lista
/// e a folha de resultados repetem, cada uma dita de um jeito só.
class PredictionDuelReading {
  PredictionDuelReading(this.source, this.picks)
    : clock = PredictionDuelClock.of(source);

  final PredictionDuelSource source;

  /// Partida → equipe: o rascunho do aparelho.
  final Map<String, String> picks;
  final PredictionDuelClock clock;

  late final Map<String, List<TournamentMatch>> _matchesByCategory = () {
    final byCategory = <String, List<TournamentMatch>>{};
    for (final match in source.allMatches) {
      byCategory.putIfAbsent(match.categoryId, () => []).add(match);
    }
    return byCategory;
  }();

  late final Map<String, String> _categoryNames = {
    for (final offer in source.tournament?.categoryOffers ?? const [])
      offer.id: offer.name.trim(),
  };

  late final List<PredictionDuelCard> missing = [
    for (final card in source.openCards)
      if (isDuelMissing(card, picks)) card,
  ];

  /// Meus palpites em jogos ao vivo.
  late final List<PredictionDuelCard> live = [
    for (final card in source.liveCards)
      if (pickOf(card) != null) card,
  ];

  /// Meus palpites em jogos que ainda não começaram.
  late final List<PredictionDuelCard> waiting = [
    for (final card in source.openCards)
      if (pickOf(card) != null) card,
  ];

  late final bool hasAnyPick = source.cards.any((c) => pickOf(c) != null);

  List<PredictionDuelCard> missingIn(String categoryId) => categoryId.isEmpty
      ? missing
      : [
          for (final card in missing)
            if (card.match.categoryId == categoryId) card,
        ];

  PredictionDuelSide? pickOf(PredictionDuelCard card) =>
      duelPickOf(card.match, picks);

  /// Quem venceu, em jogo conferido.
  PredictionDuelSide? winnerOf(PredictionDuelCard card) =>
      duelSideOfTeam(card.match, card.match.winnerId);

  bool isFinal(PredictionDuelCard card) => isChampionDecidingMatch(card.match);

  int worth(PredictionDuelCard card) => isFinal(card)
      ? kPredictionChampionTotalPoints
      : kPredictionMatchPickPoints;

  PredictionDuelRoster roster(
    PredictionDuelCard card,
    PredictionDuelSide side,
  ) => side == PredictionDuelSide.a
      ? duelRosterOf(card.teamA, teamId: card.match.teamAId)
      : duelRosterOf(card.teamB, teamId: card.match.teamBId);

  String name(PredictionDuelCard card, PredictionDuelSide side) =>
      roster(card, side).name;

  /// "Lu e Pri contra Nina e Carol".
  String versus(PredictionDuelCard card) =>
      '${name(card, PredictionDuelSide.a)} contra '
      '${name(card, PredictionDuelSide.b)}';

  /// Vazio enquanto o torneio não carregou.
  String categoryName(String categoryId) => _categoryNames[categoryId] ?? '';

  /// As categorias de [cards], na ordem em que aparecem. Fica de fora a que
  /// ainda não tem nome: não há o que escrever no filtro.
  List<PredictionDuelCategory> categoriesOf(List<PredictionDuelCard> cards) => [
    for (final id in {for (final card in cards) card.match.categoryId})
      if (categoryName(id).isNotEmpty)
        PredictionDuelCategory(id: id, name: categoryName(id)),
  ];

  /// "Semifinal".
  String phase(PredictionDuelCard card) => podiumPhaseOf(
    card.match,
    _matchesByCategory[card.match.categoryId] ?? const [],
  ).label;

  /// "Semifinal, Feminino Iniciante".
  String phaseAndCategory(PredictionDuelCard card) =>
      _joined([phase(card), categoryName(card.match.categoryId)]);

  /// "Quadra 2, previsto 15:40"; ao vivo, "Quadra 1, 2º set".
  String where(PredictionDuelCard card) {
    final match = card.match;
    final court = _courtOf(match);
    if (match.isInProgress) {
      return _joined([court, '${duelScoreOf(match).setNumber}º set']);
    }
    final time = clock.labelOf(match);
    final when = time == null ? 'horário a definir' : 'previsto $time';
    return court.isEmpty
        ? '${when[0].toUpperCase()}${when.substring(1)}'
        : '$court, $when';
  }

  /// Quantos foram em cada lado. Só de jogo travado: em jogo aberto o palpite
  /// dos outros é segredo. Nulo também sem ranking ou sem palpite de ninguém.
  ///
  /// O meu entra pelo rascunho: o ranking lido pode ser de antes dele.
  PredictionDuelCrowd? crowd(PredictionDuelCard card) {
    final match = card.match;
    final board = source.board;
    if (board == null || !(match.isInProgress || match.isCompleted)) {
      return null;
    }
    final mine = pickOf(card);
    final sides = [
      ?mine,
      for (final place in board.places)
        if (!place.isViewer) ?duelSideOfTeam(match, place.pickFor(match.id)),
    ];
    if (sides.isEmpty) return null;
    final sideA = sides.where((s) => s == PredictionDuelSide.a).length;
    final sideB = sides.length - sideA;
    return PredictionDuelCrowd(
      sideA: sideA,
      sideB: sideB,
      label: switch (mine) {
        null => 'você não palpitou',
        PredictionDuelSide.a => _withYou(sideA, sides.length),
        PredictionDuelSide.b => _withYou(sideB, sides.length),
      },
    );
  }

  /// O `courtName` antes do `courtId`: a mesa grava nos dois, mas o id pode ser
  /// o do documento da quadra.
  static String _courtOf(TournamentMatch match) {
    final named = formatCourtLabelForCard(match.courtName);
    if (named.isNotEmpty) return named;
    final label = match.effectiveCourtLabel.trim();
    return looksLikeFirestoreUid(label) ? '' : formatCourtLabelForCard(label);
  }
}

String _withYou(int count, int total) =>
    '$count de $total ${count == 1 ? 'foi' : 'foram'} com você';

String _joined(List<String> parts) =>
    parts.where((part) => part.isNotEmpty).join(', ');

/// "Falta 1 palpite", "Faltam 2 palpites".
String missingPicksLabel(int count) =>
    '${count == 1 ? 'Falta' : 'Faltam'} '
    '${countLabel(count, 'palpite', 'palpites')}';

String standingOf(PredictionDuelLead lead) => switch (lead) {
  PredictionDuelLead.ahead => 'Você está na frente',
  PredictionDuelLead.behind => 'Você está atrás',
  PredictionDuelLead.level => 'Tudo igual',
};

String shortStandingOf(PredictionDuelLead lead) => switch (lead) {
  PredictionDuelLead.ahead => 'na frente',
  PredictionDuelLead.behind => 'atrás',
  PredictionDuelLead.level => 'igual',
};

extension PredictionDuelSideOpposite on PredictionDuelSide {
  PredictionDuelSide get opposite => this == PredictionDuelSide.a
      ? PredictionDuelSide.b
      : PredictionDuelSide.a;
}
