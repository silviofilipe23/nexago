import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_view.dart';

/// Dados de exemplo da folha "Resultados", os mesmos das capturas do protótipo
/// (nomes fictícios).

const String kFeminino = 'fem-iniciante';
const String kMasculino = 'masc-intermediario';
const String kMisto = 'misto-livre';

const PredictionDuelLiveResult kLiveAhead = PredictionDuelLiveResult(
  matchId: 'live-1',
  lead: PredictionDuelLead.ahead,
  standingLabel: 'Você está na frente',
  shortStanding: 'na frente',
  pickedName: 'Hugo e Alê',
  myScore: '14-11',
  courtLabel: 'Quadra 1, 2º set',
  phaseLabel: 'Quartas, Masculino Intermediário',
  lines: [
    PredictionDuelScoreLine(
      name: 'Hugo e Alê',
      sets: '1',
      points: '14',
      isMine: true,
    ),
    PredictionDuelScoreLine(
      name: 'Maximiliano e Wellington',
      sets: '0',
      points: '11',
      isMine: false,
    ),
  ],
  crowd: PredictionDuelCrowd(
    sideA: 14,
    sideB: 12,
    label: '14 de 26 foram com você',
  ),
);

const PredictionDuelLiveResult kLiveBehind = PredictionDuelLiveResult(
  matchId: 'live-2',
  lead: PredictionDuelLead.behind,
  standingLabel: 'Você está atrás',
  shortStanding: 'atrás',
  pickedName: 'Pedro e Samuca',
  myScore: '13-16',
  courtLabel: 'Quadra 2, 2º set',
  phaseLabel: 'Quartas, Masculino Intermediário',
  lines: [
    PredictionDuelScoreLine(
      name: 'Davi e Ravi',
      sets: '1',
      points: '16',
      isMine: false,
    ),
    PredictionDuelScoreLine(
      name: 'Pedro e Samuca',
      sets: '0',
      points: '13',
      isMine: true,
    ),
  ],
  crowd: PredictionDuelCrowd(
    sideA: 16,
    sideB: 8,
    label: '8 de 24 foram com você',
  ),
);

/// Empate e sem torcida: o ranking não carregou.
const PredictionDuelLiveResult kLiveLevel = PredictionDuelLiveResult(
  matchId: 'live-3',
  lead: PredictionDuelLead.level,
  standingLabel: 'Tudo igual',
  shortStanding: 'igual',
  pickedName: 'Maximiliano e Wellington',
  myScore: '7-7',
  courtLabel: 'Quadra 3, 1º set',
  phaseLabel: 'Quartas, Misto Livre',
  lines: [
    PredictionDuelScoreLine(
      name: 'Maximiliano e Wellington',
      sets: '0',
      points: '7',
      isMine: true,
    ),
    PredictionDuelScoreLine(
      name: 'Bento e Lia',
      sets: '0',
      points: '7',
      isMine: false,
    ),
  ],
);

const List<PredictionDuelWaiting> kWaiting = [
  PredictionDuelWaiting(
    matchId: 'wait-1',
    pickedName: 'Tati e Mel',
    subtitle: 'Contra Sol e Vivi, previsto 15:40',
    semanticLabel: 'Trocar o palpite em Tati e Mel',
  ),
  PredictionDuelWaiting(
    matchId: 'wait-2',
    pickedName: 'Caio e Juca',
    subtitle: 'Contra Léo e Tom, previsto 16:20',
    semanticLabel: 'Trocar o palpite em Caio e Juca',
  ),
];

const _trail = [
  PredictionDuelVerdict.miss,
  PredictionDuelVerdict.hit,
  PredictionDuelVerdict.hit,
  PredictionDuelVerdict.miss,
  PredictionDuelVerdict.miss,
  PredictionDuelVerdict.hit,
  PredictionDuelVerdict.hit,
  PredictionDuelVerdict.hit,
  PredictionDuelVerdict.hit,
  PredictionDuelVerdict.noPick,
  PredictionDuelVerdict.hit,
  PredictionDuelVerdict.hit,
  PredictionDuelVerdict.miss,
  PredictionDuelVerdict.hit,
];

const List<PredictionDuelCategory> kCategories = [
  PredictionDuelCategory(id: kFeminino, name: 'Feminino Iniciante'),
  PredictionDuelCategory(id: kMasculino, name: 'Masculino Intermediário'),
  PredictionDuelCategory(id: kMisto, name: 'Misto Livre'),
];

PredictionDuelChecked checkedGame(
  int index,
  PredictionDuelVerdict verdict, {
  String? categoryId,
  String? name,
}) => PredictionDuelChecked(
  matchId: 'checked-$index',
  categoryId: categoryId ?? kCategories[index % kCategories.length].id,
  name: name ?? 'Dupla $index',
  resultLine: verdict == PredictionDuelVerdict.miss
      ? 'Perderam para Davi e Ravi, 2 a 1'
      : 'Venceram Davi e Ravi, 2 a 0',
  detailLine: verdict == PredictionDuelVerdict.noPick
      ? 'Quartas, você não palpitou'
      : 'Quartas, 14 de 26 foram com você',
  verdict: verdict,
  verdictLabel: switch (verdict) {
    PredictionDuelVerdict.hit => 'Você acertou',
    PredictionDuelVerdict.miss => 'Você errou',
    PredictionDuelVerdict.noPick => 'Sem palpite',
  },
  pointsLabel: switch (verdict) {
    PredictionDuelVerdict.hit => '+1',
    PredictionDuelVerdict.miss => '0',
    PredictionDuelVerdict.noPick => '',
  },
);

/// Do mais recente para o mais antigo, na ordem contrária à do traço.
List<PredictionDuelChecked> checkedFor(List<PredictionDuelVerdict> trail) => [
  for (final (index, verdict) in trail.indexed.toList().reversed)
    checkedGame(index, verdict),
];

PredictionDuelResults duelResults({
  String subtitle = '9 acertos em 13',
  String rankLabel = '9 pontos, 7º de 38',
  List<PredictionDuelLiveResult> live = const [kLiveAhead, kLiveBehind],
  List<PredictionDuelWaiting> waiting = kWaiting,
  List<PredictionDuelVerdict> trail = _trail,
  List<PredictionDuelChecked>? checked,
  List<PredictionDuelCategory> categories = kCategories,
  String? noteTitle,
  String? noteBody,
}) => PredictionDuelResults(
  subtitle: subtitle,
  rankLabel: rankLabel,
  rankSemanticLabel: '$rankLabel. Abrir o Ranking',
  live: live,
  waiting: waiting,
  checked: checked ?? checkedFor(trail),
  checkedSummary: '9 acertos em 13',
  trail: trail,
  categories: categories,
  noteTitle: noteTitle,
  noteBody: noteBody,
);

/// Tudo em dia, torcendo.
PredictionDuelResults cheeringResults() => duelResults(
  noteTitle: 'Até 9 pontos ainda em jogo para você',
  noteBody: '2 jogos ao vivo e 4 que vão começar',
);

/// Antes do primeiro jogo, sem palpite nenhum.
PredictionDuelResults emptyResults() => duelResults(
  subtitle: 'Primeiro jogo previsto 09:00',
  rankLabel: 'Ver ranking',
  live: const [],
  waiting: const [],
  trail: const [],
  categories: const [],
  noteTitle: 'Nenhum jogo começou',
  noteBody: '21 pessoas já palpitaram neste torneio',
);

/// 40 conferidos em 6 categorias, 3 ao vivo e nomes compridos.
PredictionDuelResults crowdedResults() {
  final categories = [
    ...kCategories,
    const PredictionDuelCategory(id: 'c4', name: 'Feminino Intermediário'),
    const PredictionDuelCategory(id: 'c5', name: 'Masculino Avançado 40+'),
    const PredictionDuelCategory(id: 'c6', name: 'Quinteto Misto Livre'),
  ];
  final trail = [
    for (var i = 0; i < 40; i++) PredictionDuelVerdict.values[i % 3],
  ];
  return duelResults(
    subtitle: '113 acertos em 140',
    rankLabel: '125 pontos, 107º de 1.038',
    live: const [kLiveLevel, kLiveAhead, kLiveBehind],
    trail: trail,
    categories: categories,
    checked: [
      for (var i = 39; i >= 0; i--)
        checkedGame(
          i,
          trail[i],
          categoryId: categories[i % categories.length].id,
          name: i.isEven
              ? 'Maximiliano e Wellington'
              : 'Ana Beatriz, Bernardo, Clarice, Dandara e Eduarda',
        ),
    ],
  );
}
