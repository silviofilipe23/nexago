import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';

// As três cenas do desenho aprovado, montadas à mão pelo contrato: só o que a
// folha, a doca e o corpo leem. As regras têm os testes delas no domínio.

const categoryName = 'Feminino Iniciante';
const categoryMeta = 'Dupla · Iniciante · 8 duplas';

typedef _Game = ({String a, String b, List<(int, int)> sets});

// ───────────────────────────────────────────────────────────────── Peças ──

ScoreboardFollow follow(int n, {bool on = false}) => ScoreboardFollow(
  isFollowing: on,
  label: on ? 'Placar na tela bloqueada' : 'Seguir na tela bloqueada',
  semanticsLabel: on
      ? 'Deixar de seguir o jogo $n'
      : 'Seguir o jogo $n, o placar vai para a tela bloqueada',
);

ScoreboardStagePage livePage(
  int n, {
  String court = 'Quadra 1',
  (String, int) a = ('Nina e Carol', 14),
  (String, int) b = ('Sol e Vivi', 11),
  bool isGold = false,
}) => ScoreboardStagePage(
  matchId: 'j$n',
  state: ScoreboardMatchState.live,
  kind: ScoreboardStageKind.score,
  courtLabel: court,
  gameLabel: 'Jogo $n',
  statusLabel: 'Ao vivo desde 14:52',
  statusTone: ScoreboardStatusTone.live,
  phaseLabel: isGold ? 'Final, 2º set' : 'Grupo A, set único',
  sideA: ScoreboardStageSide(name: a.$1, score: '${a.$2}', isServing: true),
  sideB: ScoreboardStageSide(name: b.$1, score: '${b.$2}'),
  isGold: isGold,
  follow: follow(n),
  shortLabel: 'jogo $n, $court',
  semanticsLabel:
      'Jogo $n, $court, ${a.$1} contra ${b.$1}, ao vivo, ${a.$2} a ${b.$2}',
);

ScoreboardStagePage clockPage(
  int n, {
  String time = '15:40',
  bool isPinned = false,
}) => ScoreboardStagePage(
  matchId: 'j$n',
  state: ScoreboardMatchState.scheduled,
  kind: ScoreboardStageKind.clock,
  courtLabel: 'Quadra 2',
  gameLabel: 'Jogo $n',
  statusLabel: 'Agendado',
  statusTone: ScoreboardStatusTone.quiet,
  phaseLabel: 'Grupo A, set único',
  sideA: const ScoreboardStageSide(name: 'Bia e Lu', score: '', isMine: true),
  sideB: const ScoreboardStageSide(name: 'Duda e Jô', score: ''),
  isPinned: isPinned,
  clockCaption: 'Previsto para hoje',
  clockTime: time,
  follow: follow(n),
  shortLabel: 'jogo $n, Quadra 2',
  semanticsLabel: 'Jogo $n, Quadra 2, previsto $time',
);

ScoreboardStripCard stripCard(ScoreboardStagePage page) => ScoreboardStripCard(
  matchId: page.matchId,
  caption: page.shortLabel,
  isLive: page.state == ScoreboardMatchState.live,
  lines: [
    ScoreboardStripLine(label: page.sideA.name, score: page.sideA.score),
    ScoreboardStripLine(label: page.sideB.name, score: page.sideB.score),
  ],
  semanticsLabel: 'Voltar ao palco. ${page.semanticsLabel}',
);

ScoreboardRow doneRow(
  int n,
  String phase,
  String a,
  String b,
  List<(int, int)> sets, {
  ScoreboardRowTone tone = ScoreboardRowTone.muted,
}) {
  final winsA = sets.where((set) => set.$1 > set.$2).length;
  final aWon = winsA * 2 > sets.length;
  ScoreboardRowSide side(String name, bool won, int Function((int, int)) mine) {
    final isMine = name == 'Bia e Lu';
    return ScoreboardRowSide(
      name: name,
      isMine: isMine,
      isDimmed: !won,
      weight: won || isMine
          ? ScoreboardNameWeight.strong
          : ScoreboardNameWeight.soft,
      cells: [
        for (final set in sets)
          ScoreboardRowCell(
            text: '${mine(set)}',
            tone: mine(set) == (set.$1 > set.$2 ? set.$1 : set.$2)
                ? ScoreboardCellTone.won
                : ScoreboardCellTone.lost,
          ),
      ],
    );
  }

  return ScoreboardRow(
    matchId: 'j$n',
    state: ScoreboardMatchState.done,
    numberLabel: '#$n',
    placeLabel: phase,
    placeTone: tone,
    sideA: side(a, aWon, (set) => set.$1),
    sideB: side(b, !aWon, (set) => set.$2),
    opensDetail: true,
    semanticsLabel: 'Abrir a partida $n. $a contra $b',
  );
}

ScoreboardRow scheduledRow(
  int n,
  String time,
  String court,
  String phase,
  String a,
  String b, {
  bool isFollowing = false,
}) {
  ScoreboardRowSide side(String name) => ScoreboardRowSide(
    name: name,
    isMine: name == 'Bia e Lu',
    weight: name == 'Bia e Lu'
        ? ScoreboardNameWeight.strong
        : ScoreboardNameWeight.regular,
  );
  return ScoreboardRow(
    matchId: 'j$n',
    state: ScoreboardMatchState.scheduled,
    numberLabel: '#$n',
    placeLabel: court,
    placeTone: ScoreboardRowTone.strong,
    sideA: side(a),
    sideB: side(b),
    timeLabel: time,
    timeCaption: phase,
    follow: follow(n, on: isFollowing),
    opensDetail: false,
    semanticsLabel: 'Pôr no palco o jogo $n. $a contra $b',
  );
}

ScoreboardRow pendingRow(
  int n,
  String time,
  String court,
  String phase,
  String a,
  String b, {
  ScoreboardRowTone tone = ScoreboardRowTone.muted,
}) {
  ScoreboardRowSide side(String name) => ScoreboardRowSide(
    name: name,
    isDimmed: true,
    weight: ScoreboardNameWeight.soft,
  );
  return ScoreboardRow(
    matchId: 'j$n',
    state: ScoreboardMatchState.pending,
    numberLabel: '#$n',
    placeLabel: court,
    placeTone: ScoreboardRowTone.muted,
    sideA: side(a),
    sideB: side(b),
    timeLabel: time,
    timeCaption: phase,
    timeCaptionTone: tone,
    opensDetail: true,
    semanticsLabel: 'Abrir a partida $n. $a contra $b',
  );
}

List<ScoreboardFilterChip> filterChips([
  String selected = ScoreboardFilterIds.all,
]) => [
  for (final (id, label) in const [
    (ScoreboardFilterIds.all, 'Tudo'),
    (ScoreboardFilterIds.mine, 'Meus jogos'),
    (ScoreboardFilterIds.myGroup, 'Meu grupo'),
    (ScoreboardFilterIds.groups, 'Grupos'),
    ('phase:Semifinal', 'Semifinal'),
    ('phase:3º lugar', '3º lugar'),
    ('phase:Final', 'Final'),
  ])
    ScoreboardFilterChip(id: id, label: label, isSelected: id == selected),
];

/// [view] com outros pedaços: o que chega quando um dado muda.
CategoryScoreboardView changed(
  CategoryScoreboardView view, {
  List<ScoreboardStagePage>? pages,
  List<ScoreboardSection>? sections,
  List<ScoreboardFilterChip>? filters,
  ScoreboardPeek? peek,
  bool withoutMyNext = false,
}) => CategoryScoreboardView(
  stagePages: pages ?? view.stagePages,
  stageSemanticsLabel: view.stageSemanticsLabel,
  strip: [for (final page in pages ?? view.stagePages) stripCard(page)],
  head: view.head,
  sections: sections ?? view.sections,
  filters: filters ?? view.filters,
  peek: peek ?? view.peek,
  myNext: withoutMyNext ? null : view.myNext,
  myDay: view.myDay,
);

// ───────────────────────────────────────────────────────────────── Cenas ──

const _groupGames = <int, _Game>{
  1: (a: 'Bia e Lu', b: 'Nina e Carol', sets: [(21, 16)]),
  2: (a: 'Duda e Jô', b: 'Sol e Vivi', sets: [(17, 21)]),
  3: (a: 'Tati e Mel', b: 'Rê e Gabi', sets: [(21, 19)]),
  4: (a: 'Malu e Isa', b: 'Maria Eduarda e Ana Carolina', sets: [(18, 21)]),
  5: (a: 'Bia e Lu', b: 'Sol e Vivi', sets: [(19, 21)]),
  6: (a: 'Nina e Carol', b: 'Duda e Jô', sets: [(21, 14)]),
  7: (a: 'Tati e Mel', b: 'Malu e Isa', sets: [(21, 12)]),
  8: (a: 'Rê e Gabi', b: 'Maria Eduarda e Ana Carolina', sets: [(22, 20)]),
  9: (a: 'Nina e Carol', b: 'Sol e Vivi', sets: [(18, 21)]),
  10: (a: 'Tati e Mel', b: 'Maria Eduarda e Ana Carolina', sets: [(23, 21)]),
  11: (a: 'Bia e Lu', b: 'Duda e Jô', sets: [(21, 15)]),
  12: (a: 'Rê e Gabi', b: 'Malu e Isa', sets: [(21, 17)]),
};

const _groupTimes = ['09:00', '09:40', '11:00', '11:40', '14:40', '15:40'];

String _groupOf(int n) =>
    const {1, 2, 5, 6, 9, 11}.contains(n) ? 'Grupo A' : 'Grupo B';

String _short(String name) =>
    name == 'Maria Eduarda e Ana Carolina' ? 'Maria E. e Ana C.' : name;

List<ScoreboardRow> _groupResults(int last) => [
  for (var n = last; n >= 1; n--)
    if (_groupGames[n] case final game?)
      doneRow(n, _groupOf(n), game.a, game.b, game.sets),
];

final _pendingSection = ScoreboardSection(
  id: 'pending:dom',
  title: 'A definir',
  subtitle: 'domingo, 14 de março',
  count: 4,
  rows: [
    pendingRow(
      13,
      '09:00',
      'Central',
      'Semifinal',
      '1º do Grupo A',
      '2º do Grupo B',
    ),
    pendingRow(
      14,
      '09:00',
      'Quadra 1',
      'Semifinal',
      '1º do Grupo B',
      '2º do Grupo A',
    ),
    pendingRow(
      15,
      '10:20',
      'Quadra 1',
      '3º lugar',
      'Perdedor do jogo 13',
      'Perdedor do jogo 14',
      tone: ScoreboardRowTone.bronze,
    ),
    pendingRow(
      16,
      '11:00',
      'Central',
      'Final',
      'Vencedor do jogo 13',
      'Vencedor do jogo 14',
      tone: ScoreboardRowTone.gold,
    ),
  ],
);

final livePages = [
  livePage(9),
  livePage(
    10,
    court: 'Quadra 2',
    a: ('Tati e Mel', 16),
    b: ('Maria Eduarda e Ana Carolina', 18),
  ),
];

/// Sábado, 15:12: dois jogos em quadra e o próximo da Bia no bloco laranja.
final saturday = CategoryScoreboardView(
  stagePages: livePages,
  stageSemanticsLabel: 'Em quadra agora',
  strip: [for (final page in livePages) stripCard(page)],
  head: ScoreboardHead(
    title: '8 de 16 jogos encerrados',
    subtitle: '2 ao vivo',
    ticks: [
      for (var i = 0; i < 8; i++) ScoreboardTick.done,
      ScoreboardTick.live,
      ScoreboardTick.live,
      ScoreboardTick.mineNext,
      for (var i = 0; i < 5; i++) ScoreboardTick.upcoming,
    ],
  ),
  myNext: ScoreboardMyNext(
    matchId: 'j11',
    timeLabel: '15:40',
    timeCaption: 'previsto',
    placeLabel: 'Quadra 2, jogo 11',
    rivalLabel: 'contra Duda e Jô',
    footLeading: 'Lá agora: jogo 10, 16 a 18',
    footTrailing: 'Chance de vitória 58%',
    follow: follow(11),
    semanticsLabel: 'Seu próximo jogo. Jogo 11. Pôr no palco',
  ),
  sections: [
    ScoreboardSection(
      id: 'scheduled:sab',
      title: 'A seguir',
      subtitle: 'horário previsto',
      count: 2,
      rows: [
        scheduledRow(
          12,
          '15:40',
          'Quadra 1',
          'Grupo B',
          'Rê e Gabi',
          'Malu e Isa',
        ),
      ],
    ),
    ScoreboardSection(
      id: 'done:sab',
      title: 'Encerrados',
      subtitle: 'mais recente primeiro',
      count: 8,
      rows: _groupResults(8),
    ),
    _pendingSection,
  ],
  filters: filterChips(),
  peek: ScoreboardPeek.myNext,
);

/// Sábado, 08:40: nada começou, o primeiro jogo da Bia é o palco.
final kickoff = CategoryScoreboardView(
  stagePages: [
    clockPage(1, time: '09:00'),
    clockPage(2, time: '09:00'),
  ],
  stageSemanticsLabel: 'Próximo a entrar em quadra',
  strip: [stripCard(clockPage(1, time: '09:00'))],
  head: ScoreboardHead(
    title: '16 jogos, nenhum começou',
    subtitle: '',
    ticks: [
      ScoreboardTick.mineNext,
      for (var i = 0; i < 15; i++) ScoreboardTick.upcoming,
    ],
  ),
  myDay: const [
    ScoreboardMyDayCard(
      matchId: 'j5',
      timeLabel: '11:00',
      ordinalLabel: 'Seu 2º jogo',
      placeLabel: 'Quadra 1, jogo 5',
      rivalLabel: 'contra Sol e Vivi',
      semanticsLabel: 'Jogo 5, previsto 11:00. Pôr no palco',
    ),
    ScoreboardMyDayCard(
      matchId: 'j11',
      timeLabel: '15:40',
      ordinalLabel: 'Seu 3º jogo',
      placeLabel: 'Quadra 2, jogo 11',
      rivalLabel: 'contra Duda e Jô',
      semanticsLabel: 'Jogo 11, previsto 15:40. Pôr no palco',
    ),
  ],
  sections: [
    ScoreboardSection(
      id: 'scheduled:sab',
      title: 'A seguir',
      subtitle: 'horário previsto',
      count: 12,
      rows: [
        for (final MapEntry(key: n, value: game) in _groupGames.entries)
          scheduledRow(
            n,
            _groupTimes[(n - 1) ~/ 2],
            n.isOdd ? 'Quadra 1' : 'Quadra 2',
            _groupOf(n),
            _short(game.a),
            _short(game.b),
          ),
      ],
    ),
    _pendingSection,
  ],
  filters: filterChips(),
  peek: ScoreboardPeek.myDay,
);

final _finalPage = livePage(
  16,
  court: 'Quadra Central',
  a: ('Sol e Vivi', 12),
  b: ('Bia e Lu', 14),
  isGold: true,
);

/// Domingo, 11:24: a final em quadra, vista por quem não joga.
final decision = CategoryScoreboardView(
  stagePages: [_finalPage],
  stageSemanticsLabel: 'Em quadra agora',
  strip: [stripCard(_finalPage)],
  head: ScoreboardHead(
    title: 'A final está em quadra',
    subtitle: '15 de 16 encerrados',
    ticks: [
      for (var i = 0; i < 15; i++) ScoreboardTick.done,
      ScoreboardTick.live,
    ],
  ),
  sections: [
    ScoreboardSection(
      id: 'done:dom',
      title: 'Encerrados hoje',
      subtitle: '14/03',
      count: 3,
      rows: [
        doneRow(15, '3º lugar', 'Rê e Gabi', 'Tati e Mel', const [
          (15, 21),
          (17, 21),
        ], tone: ScoreboardRowTone.bronze),
        doneRow(14, 'Semifinal', 'Tati e Mel', 'Bia e Lu', const [
          (21, 19),
          (16, 21),
          (12, 15),
        ]),
        doneRow(13, 'Semifinal', 'Sol e Vivi', 'Rê e Gabi', const [
          (21, 18),
          (17, 21),
          (15, 12),
        ]),
      ],
    ),
    ScoreboardSection(
      id: 'done:sab',
      title: 'Encerrados no sábado',
      subtitle: '13/03',
      count: 12,
      rows: _groupResults(12),
    ),
  ],
  filters: filterChips()
      .where((chip) => chip.id != ScoreboardFilterIds.mine)
      .toList(),
  peek: ScoreboardPeek.results,
);
