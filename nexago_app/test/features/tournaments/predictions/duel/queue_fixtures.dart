import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_view.dart';

/// Dados de exemplo da folha "Ver os N", os mesmos da captura do protótipo.

PredictionDuelQueueGame queueGame(
  String id,
  String nameA,
  String nameB,
  String phase, {
  PredictionDuelSide? pick,
  bool isFinal = false,
}) {
  final status = pick != null
      ? PredictionDuelQueueStatus.picked
      : isFinal
      ? PredictionDuelQueueStatus.missingFinal
      : PredictionDuelQueueStatus.missing;
  return PredictionDuelQueueGame(
    matchId: id,
    nameA: nameA,
    nameB: nameB,
    pick: pick,
    phaseLabel: phase,
    status: status,
    statusLabel: switch (status) {
      PredictionDuelQueueStatus.picked => 'Palpitado',
      PredictionDuelQueueStatus.missing => 'Falta',
      PredictionDuelQueueStatus.missingFinal => 'Falta, vale 4',
    },
    semanticLabel: '$nameA contra $nameB',
  );
}

PredictionDuelQueueFilter queueFilter(
  String id,
  String label, {
  int missing = 0,
  bool selected = false,
}) => PredictionDuelQueueFilter(
  categoryId: id,
  label: label,
  missing: missing,
  isSelected: selected,
  semanticLabel: missing == 0 ? '$label, em dia' : '$label, faltam $missing',
);

final _semifinals = [
  PredictionDuelQueueGroup(
    label: 'Previsto 15:40',
    games: [
      queueGame(
        'g1',
        'Sol e Vivi',
        'Tati e Mel',
        'Semifinal, Feminino Iniciante',
        pick: PredictionDuelSide.b,
      ),
      queueGame(
        'g2',
        'Lu e Pri',
        'Nina e Carol',
        'Semifinal, Feminino Iniciante',
      ),
    ],
  ),
];

final _others = [
  PredictionDuelQueueGroup(
    label: 'Previsto 16:20',
    games: [
      queueGame(
        'g3',
        'Caio e Juca',
        'Léo e Tom',
        'Semifinal, Masculino Intermediário',
        pick: PredictionDuelSide.a,
      ),
    ],
  ),
  PredictionDuelQueueGroup(
    label: 'Previsto 17:00',
    games: [
      queueGame(
        'g4',
        'Malu e Zé',
        'Isa e Théo',
        'Final, Misto Livre',
        isFinal: true,
      ),
    ],
  ),
];

/// "Faltam 2 de 4", com tudo à mostra ou só o Feminino Iniciante.
PredictionDuelQueueList missingQueue({bool onlyFeminino = false}) =>
    PredictionDuelQueueList(
      title: onlyFeminino ? 'Falta 1 de 2' : 'Faltam 2 de 4',
      filters: [
        queueFilter('', 'Todas', missing: 2, selected: !onlyFeminino),
        queueFilter(
          'fem',
          'Feminino Iniciante',
          missing: 1,
          selected: onlyFeminino,
        ),
        queueFilter('mix', 'Misto Livre', missing: 1),
        queueFilter('masc', 'Masculino Intermediário'),
      ],
      groups: [..._semifinals, if (!onlyFeminino) ..._others],
      actionLabel: onlyFeminino
          ? 'Dar o palpite que falta'
          : 'Dar os 2 que faltam',
      actionIsPrimary: true,
      actionMatchId: 'g2',
    );

/// Tudo palpitado, um jogo sem horário.
PredictionDuelQueueList doneQueue() => PredictionDuelQueueList(
  title: '1 jogo aberto',
  filters: [queueFilter('', 'Todas', selected: true)],
  groups: [
    PredictionDuelQueueGroup(
      label: 'Horário a definir',
      games: [
        queueGame(
          'g1',
          'Sol e Vivi',
          'Tati e Mel',
          'Semifinal, Feminino Iniciante',
          pick: PredictionDuelSide.b,
        ),
      ],
    ),
  ],
  actionLabel: 'Voltar ao palco',
  actionIsPrimary: false,
);

/// 40 jogos, 7 filtros e equipes de cinco.
PredictionDuelQueueList crowdedQueue() => PredictionDuelQueueList(
  title: 'Faltam 20 de 40',
  filters: [
    queueFilter('', 'Todas', missing: 20),
    for (var i = 1; i < 6; i++)
      queueFilter('c$i', 'Masculino Intermediário $i', missing: i),
    queueFilter('c6', 'Quinteto Misto Livre', missing: 5, selected: true),
  ],
  groups: [
    for (var hour = 8; hour < 18; hour++)
      PredictionDuelQueueGroup(
        label: 'Previsto ${'$hour'.padLeft(2, '0')}:00',
        games: [
          for (var i = 0; i < 4; i++)
            queueGame(
              'h$hour-$i',
              'Ana Beatriz, Bernardo, Clarice, Dandara e Eduarda',
              'Maximiliano e Wellington',
              'Quartas, Masculino Intermediário',
              pick: i.isEven ? PredictionDuelSide.a : null,
              isFinal: i == 3,
            ),
        ],
      ),
  ],
  actionLabel: 'Dar os 20 que faltam',
  actionIsPrimary: true,
  actionMatchId: 'h8-1',
);
