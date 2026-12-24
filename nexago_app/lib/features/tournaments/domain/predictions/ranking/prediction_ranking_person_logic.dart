import '../tournament_predictions_logic.dart' show isPredictionLockedForMatch;
import 'prediction_ranking_board.dart';
import 'prediction_ranking_compare.dart';
import 'prediction_ranking_view.dart';
import 'prediction_ranking_words.dart';

/// A folha de uma pessoa do ranking. Nula se ela não está no ranking ou se as
/// partidas não carregaram: acerto e comparação sairiam errados.
PredictionPersonSheet? buildPredictionPersonSheet(
  PredictionRankingBoard board, {
  required String userId,
}) {
  final place = board.placeOf(userId.trim());
  if (place == null || !board.matchesLoaded) return null;
  return place.isViewer
      ? _viewerSheet(board, place)
      : _otherSheet(board, place);
}

String _subtitleOf(PredictionRankingBoard board, PredictionPlace place) => [
  if (place.isViewer) 'Você',
  ...predictionPersonFacts(place.profile, sport: board.tournament?.sport ?? ''),
].join(', ');

// ---------------------------------------------------------------------------
// Números do alto
// ---------------------------------------------------------------------------

/// Vazio na largada: ainda não há lugar, ponto nem acerto.
List<PredictionPersonStat> _statsOf(
  PredictionRankingBoard board,
  PredictionPlace place,
) {
  if (board.phase == PredictionRankingPhase.lineup) return const [];
  return [
    PredictionPersonStat(
      value: '${place.rank}',
      suffix: 'º',
      label: 'lugar',
      note: _moveNoteOf(place.delta),
      tone: switch (place.delta ?? 0) {
        > 0 => PredictionStatTone.up,
        < 0 => PredictionStatTone.down,
        _ => PredictionStatTone.neutral,
      },
    ),
    PredictionPersonStat(
      value: '${place.points}',
      label: pointsUnit(place.points),
      note: _pointsNoteOf(place, board.viewer),
    ),
    PredictionPersonStat(
      value: '${place.hits}',
      suffix: place.decided > 0 ? 'de ${place.decided}' : '',
      label: place.hits == 1 ? 'acerto' : 'acertos',
      note: place.decided > 0 ? '${place.inPlay} em jogo' : 'sem resultado',
    ),
  ];
}

/// Sem posição anterior não há o que afirmar: o servidor só a grava quando
/// alguém pontua, então quem está desde o início também chega sem ela.
String _moveNoteOf(int? delta) =>
    delta == null ? '' : moveLabel(delta) ?? 'não mudou';

String _pointsNoteOf(PredictionPlace place, PredictionPlace? viewer) {
  if (viewer == null || place.isViewer) return picksLabel(place.picks.length);
  final gap = place.points - viewer.points;
  if (gap == 0) return 'iguais aos seus';
  return '${gap.abs()} ${gap > 0 ? 'a mais' : 'a menos'} que você';
}

// ---------------------------------------------------------------------------
// Outra pessoa
// ---------------------------------------------------------------------------

PredictionPersonSheet _otherSheet(
  PredictionRankingBoard board,
  PredictionPlace place,
) {
  final firstName = place.person.firstName;
  final comparison = comparePredictions(board, place);
  final viewerPlays = board.viewer?.picks.isNotEmpty ?? false;
  return PredictionPersonSheet(
    person: place.person,
    isViewer: false,
    subtitle: _subtitleOf(board, place),
    stats: _statsOf(board, place),
    sectionTitle: viewerPlays
        ? 'Seus palpites e os de $firstName'
        : 'Os palpites de $firstName',
    sectionLine: _commonLineOf(comparison, viewerPlays: viewerPlays),
    tabs: comparison.tabs,
    initialTab: comparison.initialTab,
    neighbors: const [],
    pendingGames: const [],
    note: _compareNoteOf(board, place, comparison),
    actionKind: PredictionPersonActionKind.openProfile,
    actionLabel: 'Ver perfil de $firstName',
  );
}

/// Só promete comparação quando há palpite em partida que ainda vai começar:
/// a cancelada nunca chega lá.
String _compareNoteOf(
  PredictionRankingBoard board,
  PredictionPlace place,
  PredictionComparison comparison,
) {
  if (comparison.tabs.isNotEmpty) {
    return 'Jogo aberto só entra aqui quando começar.';
  }
  final firstName = place.person.firstName;
  final waiting = board.cards.any(
    (card) =>
        !isPredictionLockedForMatch(card.match) &&
        place.pickFor(card.match.id) != null,
  );
  return waiting
      ? '$firstName só tem palpites em jogos que não começaram. '
            'A comparação aparece quando a partida começar.'
      : 'Ainda não há jogos para comparar com $firstName.';
}

/// Vazia para quem não palpitou: "0 jogos em comum" não diz nada.
String _commonLineOf(
  PredictionComparison comparison, {
  required bool viewerPlays,
}) {
  if (comparison.tabs.isEmpty) return 'Ainda sem jogo para comparar';
  if (!viewerPlays) return '';
  final common = countLabel(
    comparison.inCommon,
    'jogo em comum',
    'jogos em comum',
  );
  return comparison.started == 1
      ? '$common, do único que já começou'
      : '$common, dos ${comparison.started} que já começaram';
}

// ---------------------------------------------------------------------------
// Quem olha
// ---------------------------------------------------------------------------

PredictionPersonSheet _viewerSheet(
  PredictionRankingBoard board,
  PredictionPlace viewer,
) {
  final ranked = board.phase == PredictionRankingPhase.standings;
  final open = board.openForViewer;
  final pending = pendingGamesOf(board, viewer);
  return PredictionPersonSheet(
    person: viewer.person,
    isViewer: true,
    subtitle: _subtitleOf(board, viewer),
    stats: _statsOf(board, viewer),
    sectionTitle: 'Ainda em jogo para você',
    sectionLine: pending.isEmpty ? 'Nenhum palpite em jogo agora' : '',
    tabs: const [],
    initialTab: 0,
    neighbors: ranked ? _neighborsOf(board.places, viewer) : const [],
    pendingGames: pending,
    note: open == 0
        ? ''
        : 'Mais ${countLabel(open, 'partida aberta espera', 'partidas abertas esperam')}'
              ' o seu palpite.',
    actionKind: PredictionPersonActionKind.sharePosition,
    // Na largada ainda não há posição para mostrar.
    actionLabel: ranked
        ? 'Compartilhar minha posição'
        : 'Compartilhar o ranking',
  );
}

List<PredictionNeighbor> _neighborsOf(
  List<PredictionPlace> places,
  PredictionPlace viewer,
) => [
  for (final place in places)
    if ((place.rank - viewer.rank).abs() == 1)
      PredictionNeighbor(
        person: place.person,
        title: '${place.person.name}, ${place.rank}º',
        detail: _neighborDetail(place, viewer),
      ),
];

String _neighborDetail(PredictionPlace place, PredictionPlace viewer) {
  final gap = place.points - viewer.points;
  if (gap != 0) {
    final side = gap > 0 ? 'na sua frente' : 'atrás de você';
    return '${pointsLabel(gap.abs())} $side';
  }
  final extra = place.picks.length - viewer.picks.length;
  if (extra == 0) return 'Mesmos pontos, mesmo número de palpites';
  final amount = extra > 0 ? 'a mais' : 'a menos';
  return 'Mesmos pontos, ${picksLabel(extra.abs())} $amount';
}
