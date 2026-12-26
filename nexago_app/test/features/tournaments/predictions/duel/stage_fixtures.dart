import 'package:flutter/material.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_stage.dart';

/// Dados do palco montados à mão a partir do contrato, com os jogos do
/// protótipo: 4 abertos (2 sem palpite, um deles a final) e 2 ao vivo.

/// Pé da barra do topo e folha fechada num iPhone de 390 × 844.
const double kStageTop = 115;
const double kStageBottom = 174;

/// iPhone SE antigo, e o que o Modo Focus tira a mais embaixo.
const Size kStageSmall = Size(320, 568);
const double kStageSmallTop = 76;
const double kStageSmallBottom = 140;
const double kStageFocusExtra = 88;

PredictionDuelTeam stageTeam(
  List<String> names, {
  String points = '',
  String setsLabel = '',
}) {
  final name = names.length < 2
      ? names.first
      : '${names.sublist(0, names.length - 1).join(', ')} e ${names.last}';
  return PredictionDuelTeam(
    teamId: name,
    name: name,
    points: points,
    setsLabel: setsLabel,
    semanticLabel: 'Palpitar em $name',
    athletes: [
      for (final athlete in names)
        PredictionDuelAthlete(label: athlete, initials: athlete[0]),
    ],
  );
}

PredictionDuelGame stageGame(
  String id, {
  List<String> a = const ['Lu', 'Pri'],
  List<String> b = const ['Nina', 'Carol'],
  String phase = 'Semifinal, Feminino Iniciante',
  String where = 'Quadra 2, previsto 15:40',
  PredictionDuelSide? pick,
  bool isFinal = false,
  bool isLive = false,
}) {
  final sideA = stageTeam(
    a,
    points: isLive ? '14' : '',
    setsLabel: isLive ? '1 set' : '',
  );
  final sideB = stageTeam(
    b,
    points: isLive ? '11' : '',
    setsLabel: isLive ? '0 sets' : '',
  );
  return PredictionDuelGame(
    matchId: id,
    phaseLabel: phase,
    whereLabel: where,
    sideA: sideA,
    sideB: sideB,
    pick: pick,
    isLive: isLive,
    isFinal: isFinal,
    points: isFinal ? 4 : 1,
    semanticLabel: '$phase, ${sideA.name} contra ${sideB.name}',
  );
}

final PredictionDuelGame stageSemi = stageGame('semi');
final PredictionDuelGame stageFinal = stageGame(
  'final',
  a: const ['Malu', 'Zé'],
  b: const ['Isa', 'Théo'],
  phase: 'Final, Misto Livre',
  where: 'Quadra Central, previsto 17:00',
  isFinal: true,
);
final PredictionDuelGame stagePicked = stageGame(
  'picked',
  a: const ['Sol', 'Vivi'],
  b: const ['Tati', 'Mel'],
  where: 'Quadra 1, previsto 15:40',
  pick: PredictionDuelSide.b,
);
final PredictionDuelGame stageMen = stageGame(
  'men',
  a: const ['Caio', 'Juca'],
  b: const ['Léo', 'Tom'],
  phase: 'Semifinal, Masculino Intermediário',
  where: 'Quadra 1, previsto 16:20',
  pick: PredictionDuelSide.a,
);
final PredictionDuelGame stageLive = stageGame(
  'live',
  a: const ['Hugo', 'Alê'],
  b: const ['Maximiliano', 'Wellington'],
  phase: 'Quartas, Masculino Intermediário',
  where: 'Quadra 1, 2º set',
  pick: PredictionDuelSide.a,
  isLive: true,
);

final PredictionDuelGame stageLive2 = stageGame(
  'live2',
  a: const ['Davi', 'Ravi'],
  b: const ['Pedro', 'Samuca'],
  phase: 'Quartas, Masculino Intermediário',
  where: 'Quadra 2, 2º set',
  pick: PredictionDuelSide.b,
  isLive: true,
);

/// Os 4 jogos do protótipo, ao abrir.
final List<PredictionDuelGame> stageQueue = [
  stageSemi,
  stageFinal,
  stagePicked,
  stageMen,
];

const PredictionDuelFooter stageHintFooter = PredictionDuelFooter(
  title: 'Toque em quem vence',
  subtitle: 'Trava quando o jogo começar',
  canGoBack: false,
  nextLabel: 'Pular',
  nextSemanticLabel: 'Pular este jogo sem palpitar',
);
const PredictionDuelFooter stageSavedFooter = PredictionDuelFooter(
  title: 'Palpite gravado',
  subtitle: 'Toque no outro lado para trocar',
  canGoBack: true,
  nextLabel: '',
  nextSemanticLabel: 'Próximo jogo',
);
const PredictionDuelFooter stageUndoFooter = PredictionDuelFooter(
  title: 'Quem leva o título?',
  subtitle: 'Trava quando o jogo começar',
  undoLabel: 'Você foi de Lu e Pri',
  undoMatchId: 'semi',
  undoSemanticLabel: 'Trocar o palpite em Lu e Pri',
  canGoBack: true,
  nextLabel: 'Pular',
  nextSemanticLabel: 'Pular este jogo sem palpitar',
);
const PredictionDuelFooter stageFinishFooter = PredictionDuelFooter(
  title: 'Palpite gravado',
  subtitle: 'Toque no outro lado para trocar',
  canGoBack: true,
  nextLabel: '',
  nextSemanticLabel: 'Próximo jogo',
  finishLabel: 'Torcer nos 2 ao vivo',
);
const PredictionDuelFooter stageAheadFooter = PredictionDuelFooter(
  title: 'Você está na frente',
  subtitle: '14 de 26 foram com você',
  lead: PredictionDuelLead.ahead,
  canGoBack: false,
  nextLabel: '',
  nextSemanticLabel: 'Próximo jogo',
);
const PredictionDuelFooter stageBehindFooter = PredictionDuelFooter(
  title: 'Você está atrás',
  subtitle: '8 de 24 foram com você',
  lead: PredictionDuelLead.behind,
  canGoBack: true,
  nextLabel: '',
  nextSemanticLabel: 'Próximo jogo',
);

PredictionDuelSegment stageSegment(
  PredictionDuelGame game, {
  required bool isCurrent,
}) => PredictionDuelSegment(
  matchId: game.matchId,
  isCurrent: isCurrent,
  fill: game.pick == null ? 0 : 1,
  tone: game.isLive
      ? PredictionDuelSegmentTone.live
      : game.isFinal
      ? PredictionDuelSegmentTone.finalGame
      : PredictionDuelSegmentTone.plain,
  semanticLabel: 'Segmento ${game.matchId}',
);

/// Uma fila longa já agrupada: [count] horários, cada um mais vazio.
List<PredictionDuelSegment> stageHourSegments(int count) => [
  for (var i = 0; i < count; i++)
    PredictionDuelSegment(
      matchId: 'hour$i',
      isCurrent: i == 3,
      fill: 1 - i / count,
      tone: PredictionDuelSegmentTone.plain,
      semanticLabel: 'Jogos do horário $i',
    ),
];

PredictionDuelView stageView({
  List<PredictionDuelGame>? games,
  int index = 0,
  String title = 'Faltam 2 palpites',
  String scope = 'Ver os 4',
  PredictionDuelFooter footer = stageHintFooter,
  List<PredictionDuelSegment>? segments,
  PredictionDuelEmptyStage? emptyStage,
  List<PredictionDuelQueueGroup> groups = const [],
  bool showHint = false,
}) {
  final queue = games ?? stageQueue;
  return PredictionDuelView(
    header: PredictionDuelHeader(
      title: title,
      scopeLabel: scope,
      scopeSemanticLabel: 'Ver todos os jogos abertos',
    ),
    segments:
        segments ??
        [
          for (final (i, game) in queue.indexed)
            stageSegment(game, isCurrent: i == index),
        ],
    games: queue,
    currentIndex: index,
    footer: footer,
    results: const PredictionDuelResults(
      subtitle: '',
      rankLabel: '',
      rankSemanticLabel: '',
      live: [],
      waiting: [],
      checked: [],
      checkedSummary: '',
      trail: [],
      categories: [],
    ),
    queueList: PredictionDuelQueueList(
      title: '',
      filters: const [],
      groups: groups,
      actionLabel: '',
      actionIsPrimary: false,
    ),
    showHint: showHint,
    emptyStage: emptyStage,
  );
}

/// Faz o papel da seção: guarda a visão, anota o que o palco pediu e, com
/// [obeys], vai ao jogo pedido.
class StageHost extends StatefulWidget {
  const StageHost({
    super.key,
    required this.view,
    this.topInset = kStageTop,
    this.bottomInset = kStageBottom,
    this.obeys = true,
  });

  final PredictionDuelView view;
  final double topInset;
  final double bottomInset;
  final bool obeys;

  @override
  State<StageHost> createState() => StageHostState();
}

class StageHostState extends State<StageHost> {
  late PredictionDuelView view = widget.view;

  /// "goTo:final", "next", "pick:semi:a"…
  final List<String> calls = [];

  void show(PredictionDuelView next) => setState(() => view = next);

  void showIndex(int index) =>
      show(stageView(games: view.games, index: index, footer: view.footer));

  void _goTo(String matchId) {
    calls.add('goTo:$matchId');
    final index = view.games.indexWhere((game) => game.matchId == matchId);
    if (widget.obeys && index >= 0) showIndex(index);
  }

  @override
  Widget build(BuildContext context) => DuelStage(
    view: view,
    sport: 'beach_volleyball',
    topInset: widget.topInset,
    bottomInset: widget.bottomInset,
    actions: DuelStageActions(
      onPick: (matchId, side) => calls.add('pick:$matchId:${side.name}'),
      onGoTo: _goTo,
      onNext: () => calls.add('next'),
      onBack: () => calls.add('back'),
      onFinish: () => calls.add('finish'),
      onOpenQueue: () => calls.add('queue'),
      onOpenRules: () => calls.add('rules'),
      onLockedTap: () => calls.add('locked'),
    ),
  );
}
