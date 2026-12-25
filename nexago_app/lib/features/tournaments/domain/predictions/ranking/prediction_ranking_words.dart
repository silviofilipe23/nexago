/// Frases da seção Ranking que mais de um pedaço da tela usa.
library;

import '../tournament_predictions_logic.dart' show predictionDeltaLabel;

/// "1 palpite", "16 palpites".
String countLabel(int count, String one, String many) =>
    '$count ${count == 1 ? one : many}';

String pointsUnit(int points) => points == 1 ? 'ponto' : 'pontos';

String pointsLabel(int points) => '$points ${pointsUnit(points)}';

String picksLabel(int picks) => countLabel(picks, 'palpite', 'palpites');

String sentPicksLabel(int picks) =>
    countLabel(picks, 'palpite enviado', 'palpites enviados');

/// "16 palpites, 5 em jogo".
String picksSupportLine({required int picks, required int inPlay}) {
  final sent = picksLabel(picks);
  if (inPlay == 0) return sent;
  if (inPlay < picks) return '$sent, $inPlay em jogo';
  return picks == 1 ? '$sent, em jogo' : '$sent, todos em jogo';
}

/// "12 partidas abertas esperando você".
String openMatchesWaitingLabel(int count) =>
    '${countLabel(count, 'partida aberta', 'partidas abertas')} esperando você';

/// "o 3º", "o 2º e o 3º", "o 1º, o 2º e o 3º".
String placesLabel(List<int> places) {
  final named = [for (final place in places) 'o $placeº'];
  if (named.length < 2) return named.join();
  final allButLast = named.sublist(0, named.length - 1).join(', ');
  return '$allButLast e ${named.last}';
}

/// "subiu 3" ou "caiu 2". Nulo sem movimento ou sem posição anterior.
String? moveLabel(int? delta) {
  if (delta == null || delta == 0) return null;
  return delta > 0 ? 'subiu $delta' : 'caiu ${-delta}';
}

/// "7º lugar, Bia Monteiro, você, 9 pontos, subiu 3 posições".
String placeSemanticLabel({
  required int rank,
  required String name,
  required bool isViewer,
  required int points,
  required int? delta,
}) {
  final move = predictionDeltaLabel(delta);
  return [
    '$rankº lugar',
    name,
    if (isViewer) 'você',
    pointsLabel(points),
    ?move,
  ].join(', ');
}
