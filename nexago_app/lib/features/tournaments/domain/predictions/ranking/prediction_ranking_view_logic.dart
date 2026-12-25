import 'prediction_ranking_board.dart';
import 'prediction_ranking_view.dart';
import 'prediction_ranking_words.dart';

const _podiumSize = 3;
const _maxFaces = 8;

/// Acima disto a cápsula usa só o primeiro nome.
const _longNameLength = 14;

const _vacantHeadline = 'O pódio está vago';
const _firstResultLine = 'O primeiro resultado põe gente aqui.';

/// A seção Ranking inteira, em texto pronto.
PredictionRankingView buildPredictionRankingView(PredictionRankingBoard board) {
  final inDispute = board.phase == PredictionRankingPhase.standings;
  return PredictionRankingView(
    tournamentName: board.tournament?.name.trim() ?? '',
    progressLine: _progressLine(board),
    phase: board.phase,
    podium: inDispute ? _podiumOf(board.places) : const [],
    rows: inDispute ? _rowsOf(board.places) : const [],
    lineup: inDispute ? null : _lineupOf(board),
    viewer: _viewerOf(board),
    action: _actionOf(board),
    totalPlayers: board.places.length,
  );
}

String _progressLine(PredictionRankingBoard board) => [
  if (board.decidedCount > 0)
    countLabel(board.decidedCount, 'jogo decidido', 'jogos decididos'),
  if (board.liveCount > 0) '${board.liveCount} ao vivo',
].join(', ');

// ---------------------------------------------------------------------------
// Em disputa
// ---------------------------------------------------------------------------

List<PredictionPodiumStep> _podiumOf(List<PredictionPlace> places) {
  final top = places.take(_podiumSize).toList();
  return [
    for (final (index, place) in top.indexed)
      PredictionPodiumStep(
        person: place.person,
        place: place.rank,
        tier: _tierOf(top, index),
        points: place.points,
        pointsUnit: pointsUnit(place.points),
        picksLabel: picksLabel(place.picks.length),
        isViewer: place.isViewer,
        semanticLabel: _semanticsOf(place),
      ),
  ];
}

/// Quantas vezes os pontos caíram até este degrau.
int _tierOf(List<PredictionPlace> top, int index) => [
  for (var i = 1; i <= index; i++)
    if (top[i].points < top[i - 1].points) i,
].length;

List<PredictionRankingRow> _rowsOf(List<PredictionPlace> places) => [
  for (final place in places.skip(_podiumSize))
    PredictionRankingRow(
      person: place.person,
      rank: place.rank,
      delta: place.delta,
      points: place.points,
      pointsUnit: pointsUnit(place.points),
      supportLine: picksSupportLine(
        picks: place.picks.length,
        inPlay: place.inPlay,
      ),
      tieNote: _tieNoteOf(place, places),
      isViewer: place.isViewer,
      semanticLabel: _semanticsOf(place),
    ),
];

/// Só a primeira linha fora do pódio explica por que empatou e não subiu.
String? _tieNoteOf(PredictionPlace place, List<PredictionPlace> places) {
  if (place.rank != _podiumSize + 1) return null;
  final tied = [
    for (final step in places.take(_podiumSize))
      if (step.points == place.points) step.rank,
  ];
  return tied.isEmpty ? null : 'Empate com ${placesLabel(tied)}';
}

String _semanticsOf(PredictionPlace place) => placeSemanticLabel(
  rank: place.rank,
  name: place.person.name,
  isViewer: place.isViewer,
  points: place.points,
  delta: place.delta,
);

// ---------------------------------------------------------------------------
// Quem olha
// ---------------------------------------------------------------------------

PredictionViewerCapsule _viewerOf(PredictionRankingBoard board) {
  final viewer = board.viewer;
  if (viewer == null) return _outsideCapsule(board);
  if (board.phase == PredictionRankingPhase.lineup) {
    return _waitingCapsule(board, viewer);
  }
  return _rankedCapsule(board, viewer);
}

PredictionViewerCapsule _rankedCapsule(
  PredictionRankingBoard board,
  PredictionPlace viewer,
) {
  final onPodium = viewer.rank <= _podiumSize;
  final destination = onPodium ? 'Voltar ao pódio' : 'Ir para a sua linha';
  return PredictionViewerCapsule(
    standing: PredictionViewerStanding.ranked,
    person: viewer.profile == null ? null : viewer.person,
    title: 'Você, ${viewer.rank}º de ${board.places.length}',
    detail: _distanceOf(viewer, board.places),
    delta: viewer.delta,
    moveLabel: moveLabel(viewer.delta),
    points: viewer.points,
    pointsUnit: pointsUnit(viewer.points),
    rowIndex: onPodium ? null : viewer.rank - _podiumSize - 1,
    semanticLabel: '${_semanticsOf(viewer)}. $destination',
  );
}

/// "1 ponto atrás de Théo Barros": sempre em relação a quem está logo acima.
String _distanceOf(PredictionPlace viewer, List<PredictionPlace> places) {
  if (viewer.rank == 1) return 'Na frente de todo mundo';
  final above = places[viewer.rank - 2];
  final person = above.person;
  final gap = above.points - viewer.points;
  if (gap == 0) return 'Mesmos pontos de ${person.firstName}';
  final name = person.name.length > _longNameLength
      ? person.firstName
      : person.name;
  return '${pointsLabel(gap)} atrás de $name';
}

PredictionViewerCapsule _waitingCapsule(
  PredictionRankingBoard board,
  PredictionPlace viewer,
) {
  const title = 'Você está dentro';
  final open = board.openForViewer;
  final detail = open > 0
      ? openMatchesWaitingLabel(open)
      : sentPicksLabel(viewer.picks.length);
  return PredictionViewerCapsule(
    standing: PredictionViewerStanding.waiting,
    person: viewer.profile == null ? null : viewer.person,
    title: title,
    detail: detail,
    semanticLabel: '$title. $detail',
  );
}

PredictionViewerCapsule _outsideCapsule(PredictionRankingBoard board) {
  const title = 'Você ainda não palpitou';
  final detail = _outsideDetail(board);
  final profile = board.viewerProfile;
  return PredictionViewerCapsule(
    standing: PredictionViewerStanding.outside,
    person: profile == null ? null : predictionPersonOf(profile.uid, profile),
    title: title,
    detail: detail,
    semanticLabel: '$title. $detail',
  );
}

String _outsideDetail(PredictionRankingBoard board) {
  if (!board.matchesLoaded) return 'As partidas não carregaram';
  final open = board.openForViewer;
  return open > 0
      ? openMatchesWaitingLabel(open)
      : 'Nenhuma partida aberta agora';
}

PredictionRankingAction _actionOf(PredictionRankingBoard board) {
  final open = board.openForViewer;
  if (open > 0) {
    return PredictionRankingAction(
      kind: PredictionRankingActionKind.givePicks,
      label: board.viewer == null
          ? 'Dar meus palpites'
          : 'Dar ${picksLabel(open)}',
    );
  }
  final ranked =
      board.viewer != null && board.phase == PredictionRankingPhase.standings;
  return ranked
      ? const PredictionRankingAction(
          kind: PredictionRankingActionKind.sharePosition,
          label: 'Compartilhar minha posição',
        )
      : const PredictionRankingAction(
          kind: PredictionRankingActionKind.shareRanking,
          label: 'Compartilhar o ranking',
        );
}

// ---------------------------------------------------------------------------
// Largada
// ---------------------------------------------------------------------------

PredictionLineup _lineupOf(PredictionRankingBoard board) {
  final places = board.places;
  final inside = places.isEmpty
      ? ''
      : countLabel(
          places.length,
          'atleta já está dentro',
          'atletas já estão dentro',
        );
  return PredictionLineup(
    headline: _vacantHeadline,
    body: _lineupBody(board),
    insideLabel: inside,
    insideSemanticLabel: inside.isEmpty ? '' : '$inside. Ver a lista',
    faces: [for (final place in places.take(_maxFaces)) place.person],
    extraFaces: places.length > _maxFaces ? places.length - _maxFaces : 0,
    listTitle: 'Quem já está dentro',
    listNote: places.isEmpty
        ? ''
        : 'Todo mundo com ${pointsLabel(0)}. Os lugares saem no primeiro resultado.',
    people: [for (final place in places) _lineupRowOf(place)],
  );
}

/// Só convida a entrar quem está fora e enquanto há partida aberta.
String _lineupBody(PredictionRankingBoard board) {
  final canEnter = board.openForViewer > 0;
  if (board.places.isEmpty) {
    return canEnter
        ? 'Ninguém palpitou neste torneio ainda.\n'
              'O primeiro palpite pode ser o seu.'
        : 'Ninguém palpitou neste torneio ainda.';
  }
  if (board.viewer != null) {
    return '$_firstResultLine\nSeus palpites já estão valendo.';
  }
  return canEnter
      ? '$_firstResultLine\nDá tempo de entrar na disputa.'
      : _firstResultLine;
}

PredictionLineupRow _lineupRowOf(PredictionPlace place) {
  final sent = sentPicksLabel(place.picks.length);
  return PredictionLineupRow(
    person: place.person,
    supportLine: sent,
    semanticLabel: [
      place.person.name,
      if (place.isViewer) 'você',
      sent,
    ].join(', '),
  );
}
