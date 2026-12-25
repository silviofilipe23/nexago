import 'package:nexago_app/features/tournaments/domain/predictions/ranking/prediction_ranking_view.dart';

import 'ranking_test_support.dart';

/// Telas prontas da seção Ranking, montadas à mão (nomes fictícios), para os
/// testes de widget não dependerem da lógica que monta o contrato.

const String kFixtureViewerId = 'voce';

PredictionRankingPerson _person(String name, {String? userId}) =>
    rankingPerson(name, userId: userId);

final PredictionRankingPerson fixtureViewer = _person(
  'Bia Monteiro',
  userId: kFixtureViewerId,
);

PredictionPodiumStep fixtureStep(
  int place,
  String name,
  int points, {
  int tier = -1,
  int picks = 16,
  bool isViewer = false,
}) => PredictionPodiumStep(
  person: _person(name, userId: isViewer ? kFixtureViewerId : null),
  place: place,
  tier: tier < 0 ? place - 1 : tier,
  points: points,
  pointsUnit: points == 1 ? 'ponto' : 'pontos',
  picksLabel: '$picks palpites',
  isViewer: isViewer,
  semanticLabel: '$placeº lugar, $name, $points pontos',
);

PredictionRankingRow fixtureRow(
  int rank,
  String name,
  int points, {
  int? delta = 0,
  String supportLine = '14 palpites, 2 em jogo',
  String? tieNote,
  bool isViewer = false,
}) => PredictionRankingRow(
  person: isViewer ? fixtureViewer : _person(name),
  rank: rank,
  delta: delta,
  points: points,
  pointsUnit: points == 1 ? 'ponto' : 'pontos',
  supportLine: supportLine,
  tieNote: tieNote,
  isViewer: isViewer,
  semanticLabel: '$rankº lugar, $name, $points pontos',
);

const List<String> _fieldNames = [
  'Caio Antunes',
  'Lara Figueiredo',
  'Otávio Sampaio',
  'Nina Prado',
  'Heitor Vasconcelos',
  'Marina Leal',
  'Ian Coutinho',
  'Sofia Rezende',
  'Bento Machado',
  'Clara Diniz',
  'Raul Teixeira',
  'Alice Moura',
  'Enzo Paiva',
  'Lívia Brandão',
  'Tomás Queiroz',
  'Maitê Salles',
  'Vicente Arruda',
  'Helena Bastos',
  'Joaquim Pires',
  'Isis Carvalho',
  'Murilo Sena',
  'Olívia Tavares',
  'Samuel Guerra',
  'Cecília Nogueira',
  'Davi Lucena',
  'Antonella Rios',
  'Gael Pacheco',
  'Luna Esteves',
  'Noah Cordeiro',
  'Aurora Vidal',
  'Levi Fontes',
];

/// Em disputa: 38 pessoas, quem olha em 7º, 2º e 3º empatados em pontos e o
/// 4º empatado com eles.
PredictionRankingView fixtureStandingsView({
  bool viewerOnPodium = false,
  PredictionRankingAction action = const PredictionRankingAction(
    kind: PredictionRankingActionKind.givePicks,
    label: 'Dar 2 palpites',
  ),
}) {
  final rows = <PredictionRankingRow>[
    fixtureRow(
      4,
      'Théo Barros',
      11,
      delta: 1,
      supportLine: '15 palpites, 3 em jogo',
      tieNote: 'Empate com o 2º e o 3º',
    ),
    fixtureRow(5, 'Duda Maranhão Albuquerque', 10, delta: -2),
    fixtureRow(6, 'Pietro Nogueira', 10, delta: null),
    if (viewerOnPodium)
      fixtureRow(7, 'Yasmin Torres', 9, delta: 3)
    else
      fixtureRow(
        7,
        fixtureViewer.name,
        9,
        delta: 3,
        supportLine: '14 palpites, 2 em jogo',
        isViewer: true,
      ),
    for (var i = 0; i < _fieldNames.length; i++)
      fixtureRow(
        8 + i,
        _fieldNames[i],
        (8 - i ~/ 4).clamp(0, 8),
        delta: switch (i % 5) {
          0 => 1,
          1 => -1,
          _ => 0,
        },
        supportLine: i.isEven ? '12 palpites, 1 em jogo' : '9 palpites',
      ),
  ];
  return PredictionRankingView(
    tournamentName: 'Copa Areia Dourada',
    progressLine: '14 jogos decididos, 2 ao vivo',
    phase: PredictionRankingPhase.standings,
    podium: [
      fixtureStep(1, 'Rafa Lima', 12, isViewer: viewerOnPodium),
      fixtureStep(2, 'Malu Castro', 11, picks: 17),
      fixtureStep(3, 'Guilherme Albuquerque Neto', 11, tier: 1),
    ],
    rows: rows,
    viewer: viewerOnPodium
        ? PredictionViewerCapsule(
            standing: PredictionViewerStanding.ranked,
            person: fixtureViewer,
            title: 'Você, 1º de 38',
            detail: 'Na frente de todo mundo',
            points: 12,
            pointsUnit: 'pontos',
            semanticLabel: '1º lugar, Bia Monteiro, você, 12 pontos',
          )
        : PredictionViewerCapsule(
            standing: PredictionViewerStanding.ranked,
            person: fixtureViewer,
            title: 'Você, 7º de 38',
            detail: '1 ponto atrás de Pietro',
            delta: 3,
            moveLabel: 'subiu 3',
            points: 9,
            pointsUnit: 'pontos',
            rowIndex: 3,
            semanticLabel:
                '7º lugar, Bia Monteiro, você, 9 pontos, subiu 3 posições. '
                'Ir para a sua linha',
          ),
    action: action,
    totalPlayers: 38,
  );
}

/// Em disputa com só duas pessoas: o 3º degrau fica vago e não há linhas.
PredictionRankingView fixtureShortStandingsView() => PredictionRankingView(
  tournamentName: 'Copa Areia Dourada',
  progressLine: '1 jogo decidido',
  phase: PredictionRankingPhase.standings,
  podium: [
    fixtureStep(1, 'Rafa Lima', 1, picks: 4),
    fixtureStep(2, fixtureViewer.name, 0, picks: 3, isViewer: true),
  ],
  rows: const [],
  viewer: PredictionViewerCapsule(
    standing: PredictionViewerStanding.ranked,
    person: fixtureViewer,
    title: 'Você, 2º de 2',
    detail: '1 ponto atrás de Rafa',
    points: 0,
    pointsUnit: 'pontos',
    semanticLabel: '2º lugar, Bia Monteiro, você, 0 pontos',
  ),
  action: const PredictionRankingAction(
    kind: PredictionRankingActionKind.sharePosition,
    label: 'Compartilhar minha posição',
  ),
  totalPlayers: 2,
);

/// Antes do primeiro resultado: 12 pessoas dentro, quem olha ainda fora.
PredictionRankingView fixtureLineupView({int inside = 12}) {
  final people = [for (final name in _fieldNames.take(inside)) _person(name)];
  const facesShown = 8;
  return PredictionRankingView(
    tournamentName: 'Copa Areia Dourada',
    progressLine: '',
    phase: PredictionRankingPhase.lineup,
    podium: const [],
    rows: const [],
    lineup: PredictionLineup(
      headline: 'O pódio está vago',
      body:
          'O primeiro resultado põe gente aqui.\n'
          'Dá tempo de entrar na disputa.',
      insideLabel: inside == 0 ? '' : '$inside atletas já estão dentro',
      insideSemanticLabel: inside == 0
          ? ''
          : '$inside atletas já estão dentro. Ver a lista',
      faces: people.take(facesShown).toList(),
      extraFaces: inside > facesShown ? inside - facesShown : 0,
      listTitle: 'Quem já está dentro',
      listNote:
          'Todo mundo com 0 pontos. Os lugares saem no primeiro resultado.',
      people: [
        for (final person in people)
          PredictionLineupRow(
            person: person,
            supportLine: '12 palpites enviados',
            semanticLabel: '${person.name}, 12 palpites enviados',
          ),
      ],
    ),
    viewer: const PredictionViewerCapsule(
      standing: PredictionViewerStanding.outside,
      title: 'Você ainda não palpitou',
      detail: '12 partidas abertas esperando você',
      semanticLabel:
          'Você ainda não palpitou. 12 partidas abertas esperando você',
    ),
    action: const PredictionRankingAction(
      kind: PredictionRankingActionKind.givePicks,
      label: 'Dar meus palpites',
    ),
    totalPlayers: inside,
  );
}

PredictionCompareGame fixtureGame(
  String id, {
  String where = 'Masculino Intermediário, Grupo B',
  String outcome = 'Théo acertou',
  bool live = false,
  String sideA = 'Davi e Ravi',
  String sideB = 'Luan e Breno',
  int winner = 0,
  int viewerPick = 1,
  int otherPick = 0,
}) => PredictionCompareGame(
  matchId: id,
  whereLabel: where,
  outcomeLabel: live ? 'Ao vivo' : outcome,
  isLive: live,
  sides: [
    for (final (index, name) in [sideA, sideB].indexed)
      PredictionCompareSide(
        name: name,
        won: !live && winner == index,
        lost: !live && winner != index,
        pickedByViewer: viewerPick == index,
        pickedByOther: otherPick == index,
      ),
  ],
);

/// A folha de outra pessoa, com os três recortes da comparação.
PredictionPersonSheet fixtureOtherSheet({bool withCompare = true}) =>
    PredictionPersonSheet(
      person: rankingPerson('Théo Barros'),
      isViewer: false,
      subtitle: 'Intermediário, Goiânia',
      stats: const [
        PredictionPersonStat(
          value: '6',
          suffix: 'º',
          label: 'lugar',
          note: 'subiu 1',
          tone: PredictionStatTone.up,
        ),
        PredictionPersonStat(
          value: '10',
          label: 'pontos',
          note: '1 a mais que você',
        ),
        PredictionPersonStat(
          value: '10',
          suffix: 'de 12',
          label: 'acertos',
          note: '2 em jogo',
        ),
      ],
      sectionTitle: 'Seus palpites e os de Théo',
      sectionLine: withCompare
          ? '12 jogos em comum, dos 16 que já começaram'
          : 'Ainda sem jogo para comparar',
      tabs: !withCompare
          ? const []
          : [
              PredictionCompareTab(
                kind: PredictionCompareTabKind.differ,
                count: 3,
                label: 'diferentes',
                summary: 'Você acertou 1, Théo acertou 1. 1 está ao vivo.',
                games: [
                  fixtureGame('m1'),
                  fixtureGame(
                    'm2',
                    where: 'Feminino Open, Quartas',
                    outcome: 'Você acertou',
                    sideA: 'Lia e Manu',
                    sideB: 'Jade e Cora',
                    winner: 1,
                  ),
                  fixtureGame(
                    'm3',
                    where: 'Misto Iniciante, Semifinal',
                    live: true,
                    sideA: 'Equipe Maré Alta do Cerrado',
                    sideB: 'Dupla Pé na Areia',
                  ),
                ],
              ),
              PredictionCompareTab(
                kind: PredictionCompareTabKind.same,
                count: 9,
                label: 'iguais',
                summary: 'Vocês acertaram 7 e erraram 2.',
                games: [
                  for (var i = 0; i < 9; i++)
                    fixtureGame(
                      's$i',
                      outcome: i < 7 ? 'Os dois acertaram' : 'Os dois erraram',
                      winner: i < 7 ? 0 : 1,
                      viewerPick: 0,
                    ),
                ],
              ),
              PredictionCompareTab(
                kind: PredictionCompareTabKind.onlyOne,
                count: 1,
                label: 'só um deu',
                summary: 'Théo acertou 1.',
                games: [fixtureGame('o1', viewerPick: -1)],
              ),
            ],
      initialTab: 0,
      neighbors: const [],
      pendingGames: const [],
      note: withCompare
          ? 'Jogo aberto só entra aqui quando começar.'
          : 'Théo só tem palpites em jogos que não começaram. '
                'A comparação aparece quando a partida começar.',
      actionKind: PredictionPersonActionKind.openProfile,
      actionLabel: 'Ver perfil de Théo',
    );

/// A folha de quem olha: vizinhos e palpites ainda em jogo.
PredictionPersonSheet fixtureViewerSheet() => PredictionPersonSheet(
  person: fixtureViewer,
  isViewer: true,
  subtitle: 'Você, Iniciante, Goiânia',
  stats: const [
    PredictionPersonStat(
      value: '7',
      suffix: 'º',
      label: 'lugar',
      note: 'subiu 3',
      tone: PredictionStatTone.up,
    ),
    PredictionPersonStat(value: '9', label: 'pontos', note: '14 palpites'),
    PredictionPersonStat(
      value: '9',
      suffix: 'de 12',
      label: 'acertos',
      note: '2 em jogo',
    ),
  ],
  sectionTitle: 'Ainda em jogo para você',
  sectionLine: '',
  tabs: const [],
  initialTab: 0,
  neighbors: [
    PredictionNeighbor(
      person: rankingPerson('Pietro Nogueira'),
      title: 'Pietro Nogueira, 6º',
      detail: '1 ponto na sua frente',
    ),
    PredictionNeighbor(
      person: rankingPerson('Caio Antunes'),
      title: 'Caio Antunes, 8º',
      detail: '1 ponto atrás de você',
    ),
  ],
  pendingGames: [
    fixtureGame(
      'p1',
      live: true,
      where: 'Misto Iniciante, Semifinal',
      viewerPick: 0,
      otherPick: -1,
    ),
    fixtureGame(
      'p2',
      live: true,
      where: 'Feminino Open, Final',
      sideA: 'Lia e Manu',
      sideB: 'Jade e Cora',
      viewerPick: 1,
      otherPick: -1,
    ),
  ],
  note: 'Mais 2 partidas abertas esperam o seu palpite.',
  actionKind: PredictionPersonActionKind.sharePosition,
  actionLabel: 'Compartilhar minha posição',
);
