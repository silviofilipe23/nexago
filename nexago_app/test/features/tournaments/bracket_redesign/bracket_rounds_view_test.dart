import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'
    show RenderParagraph, RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_bracket_rounds.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_set.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_matches_logic.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/bracket_rounds/bracket_rounds_layout.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/bracket_rounds/bracket_rounds_view.dart';

import 'bracket_redesign_fixtures.dart';

const _me = {bracketSampleAthleteTeamId};

BracketRoundsPhase _phase(
  String key,
  String label,
  String short,
  List<TournamentMatch> matches,
  List<int?> advance, {
  BracketRoundsPhaseKind kind = BracketRoundsPhaseKind.knockout,
  BracketRoundsPhaseStatus status = BracketRoundsPhaseStatus.upcoming,
  bool mine = false,
  List<TournamentMatchPoolGroup> pools = const [],
}) =>
    BracketRoundsPhase(
      key: key,
      label: label,
      shortLabel: short,
      kind: kind,
      status: status,
      matches: matches,
      advanceIndex: advance,
      hasAthleteMatch: mine,
      pools: pools,
    );

BracketRounds _rounds({
  BracketSampleScenario scenario = BracketSampleScenario.quarterUpcoming,
  bool spectator = false,
  int? initial,
  List<BracketRoundsPhase> before = const [],
}) {
  final byNumber = {
    for (final m in bracketSampleMatches(scenario: scenario)) m.matchNumber: m,
  };
  List<TournamentMatch> range(int a, int b) => [
        for (var n = a; n <= b; n++) byNumber[n]!,
      ];
  final over = scenario == BracketSampleScenario.champion;
  final ahead =
      over ? BracketRoundsPhaseStatus.done : BracketRoundsPhaseStatus.upcoming;
  final phases = [
    ...before,
    _phase(
      'ko-1',
      'Oitavas de final',
      'Oitavas',
      range(17, 24),
      const [0, 0, 1, 1, 2, 2, 3, 3],
      status: BracketRoundsPhaseStatus.done,
      mine: !spectator,
    ),
    _phase(
      'ko-2',
      'Quartas de final',
      'Quartas',
      range(25, 28),
      const [0, 0, 1, 1],
      status:
          over ? BracketRoundsPhaseStatus.done : BracketRoundsPhaseStatus.live,
      mine: !spectator,
    ),
    _phase(
        'ko-3',
        'Semifinais',
        'Semi',
        range(29, 30),
        const [
          0,
          0,
        ],
        status: ahead),
    _phase(
      BracketRoundsPhase.finalsKey,
      'Final',
      'Final',
      [byNumber[32]!, byNumber[31]!],
      const [null, null],
      kind: BracketRoundsPhaseKind.finals,
      status: ahead,
    ),
  ];
  return BracketRounds(
    phases: phases,
    initialPhaseIndex: initial ?? before.length + (over ? 3 : 1),
    athleteMatchId: spectator
        ? null
        : over
            ? 'm32'
            : 'm25',
  );
}

Widget _view(
  BracketRounds rounds, {
  Map<String, TournamentMatchCardViewModel>? cards,
  Set<String> teams = _me,
  ValueChanged<String>? onOpen,
  String? focus,
  VoidCallback? onTree,
}) =>
    BracketRoundsView(
      rounds: rounds,
      cardsById: cards ?? bracketSampleCardsById(),
      athleteTeamIds: teams,
      onOpenMatch: onOpen ?? (_) {},
      initialFocusMatchId: focus,
      onOpenInteractiveBracket: onTree,
      now: () => bracketSampleNow,
    );

/// O ponto "ao vivo" pulsa para sempre: `pumpAndSettle` nunca terminaria.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 60; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// O ambiente de teste troca sombra desfocada por um bloco sólido; a imagem
/// para conferência precisa da sombra de verdade.
Future<void> _shot(WidgetTester tester, String name) async {
  void repaint(RenderObject node) {
    node.markNeedsPaint();
    node.visitChildren(repaint);
  }

  final root = tester.renderObject(find.byKey(bracketShotKey));
  debugDisableShadows = false;
  repaint(root);
  await tester.pump();
  await saveBracketSnapshot(tester, name);
  debugDisableShadows = true;
  repaint(root);
  await tester.pump();
}

/// A view como a página a usa: com algo opaco logo acima.
Widget _underHeader(Widget view, {ThemeData? theme}) => Theme(
      data: theme ?? AppTheme.dark,
      child: Builder(
        builder: (context) => ColoredBox(
          color: Theme.of(context).colorScheme.surfaceContainerLowest,
          child: Column(
            children: [
              SizedBox(
                height: 60,
                child: Center(
                  child: Text(
                    'Chave e Jogos',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
              ),
              Expanded(child: view),
            ],
          ),
        ),
      ),
    );

/// Maior diferença de canal entre o fundo e a borda da view: a linha do topo e,
/// com a página parada, o lado direito (no arrasto passam cards por ali).
Future<int> _seam(WidgetTester tester, {bool side = false}) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(bracketShotKey),
  );
  final (bytes, width) = (await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    return (data!, image.width);
  }))!;
  List<int> at(int x, int y) =>
      [for (var c = 0; c < 3; c++) bytes.getUint8((y * width + x) * 4 + c)];
  final base = at(2, 2);
  var worst = 0;
  for (final (x, y) in [
    for (var x = 0; x < width; x += 5) (x, 61),
    if (side)
      for (var y = 160; y < 600; y += 20) (width - 1, y),
  ]) {
    final pixel = at(x, y);
    for (var c = 0; c < 3; c++) {
      worst = worst < (pixel[c] - base[c]).abs()
          ? (pixel[c] - base[c]).abs()
          : worst;
    }
  }
  return worst;
}

Finder _rail(String key) => find.byKey(ValueKey('bracket-rail-$key'));
Finder _card(String id) => find.byKey(ValueKey('bracket-card-$id'));

bool _isSelected(WidgetTester tester, String key) =>
    tester
        .widget<Semantics>(
          find.ancestor(of: _rail(key), matching: find.byType(Semantics)).first,
        )
        .properties
        .selected ??
    false;

double _fabOpacity(WidgetTester tester) => tester
    .widget<AnimatedOpacity>(find.byKey(const ValueKey('bracket-my-match')))
    .opacity;

TournamentMatch _simple(
  int number, {
  required String a,
  required String b,
  String type = 'knockout',
  int round = 1,
  String pool = '',
  bool done = false,
  bool canceled = false,
  List<TournamentMatchSet> sets = const [],
  DateTime? time,
  String? court,
}) =>
    TournamentMatch(
      id: 'x$number',
      tournamentId: bracketSampleTournamentId,
      categoryId: bracketSampleCategoryId,
      round: round,
      matchType: pool.isEmpty ? type : 'group',
      poolId: pool,
      teamAId: a.contains('#') ? '' : 'a$number',
      teamBId: b.contains('#') ? '' : 'b$number',
      status: done
          ? TournamentMatchStatus.completed
          : canceled
              ? TournamentMatchStatus.canceled
              : TournamentMatchStatus.scheduled,
      resultA: '',
      resultB: '',
      isGroupMatch: pool.isNotEmpty,
      matchNumber: number,
      sets: sets,
      winnerId: done ? 'a$number' : null,
      scheduleTime: time,
      teamADescription: a,
      teamBDescription: b,
      courtName: court,
    );

Map<String, TournamentMatchCardViewModel> _cardsOf(BracketRounds rounds) {
  final sample = bracketSampleCardsById();
  TournamentMatchCardTeamViewModel team(String name, int seed) =>
      TournamentMatchCardTeamViewModel(
        displayName: name,
        players: name.contains('#')
            ? const []
            : [
                for (final part in name.split(' / '))
                  TournamentMatchCardPlayerViewModel(
                    initials: part.substring(0, 2).toUpperCase(),
                    avatarColor: Colors.blue,
                    name: part,
                  ),
              ],
      );
  return {
    for (final phase in rounds.phases)
      for (final m in phase.matches)
        m.id: sample[m.id] ??
            TournamentMatchCardViewModel(
              match: m,
              teamA: team(m.teamADescription!, m.matchNumber),
              teamB: team(m.teamBDescription!, m.matchNumber + 1),
            ),
  };
}

const _names = [
  'Nunes / Farias',
  'Rocha / Vidal',
  'Paiva / Sena',
  'Leal / Duarte',
  'Assis / Borba',
  'Moura / Teles',
];

BracketRoundsPhase _groups() {
  var number = 1;
  final pools = [
    for (final label in ['Grupo A', 'Grupo B', 'Grupo C'])
      TournamentMatchPoolGroup(
        poolLabel: label,
        matches: [
          for (var i = 0; i < 3; i++)
            _simple(
              number,
              a: _names[number % 6],
              b: _names[(number++ + 2) % 6],
              pool: label,
              done: label != 'Grupo C',
              sets: label != 'Grupo C'
                  ? const [
                      TournamentMatchSet(a: 21, b: 18),
                      TournamentMatchSet(a: 19, b: 21),
                      TournamentMatchSet(a: 15, b: 12),
                    ]
                  : const [],
              time: DateTime.utc(2026, 12, 27, 14, 30),
              court: '$i',
            ),
        ],
      ),
  ];
  return _phase(
    BracketRoundsPhase.groupsKey,
    'Fase de grupos',
    'Grupos',
    [for (final p in pools) ...p.matches],
    List.filled(9, null),
    kind: BracketRoundsPhaseKind.groups,
    pools: pools,
  );
}

BracketRounds _doubleElim() {
  var number = 100;
  List<TournamentMatch> make(int count, String type, int round) => [
        for (var i = 0; i < count; i++)
          _simple(
            number,
            a: round == 1 ? _names[number % 6] : 'Vencedor Jogo #${number - 4}',
            b: round == 1
                ? _names[(number++ + 1) % 6]
                : 'Perdedor Jogo #${number++ - 6}',
            type: type,
            round: round,
            time: DateTime.utc(2026, 12, 27, 15 + round),
            court: 'Quadra ${i + 1}',
          ),
      ];
  return BracketRounds(
    phases: [
      _phase('WB1', 'WB1', 'WB1', make(4, 'WB', 1), const [0, 0, 1, 1]),
      _phase('LB1', 'LB1', 'LB1', make(2, 'LB', 1), const [null, null]),
      _phase('WB2', 'WB2', 'WB2', make(2, 'WB', 2), const [null, null]),
      _phase('LB2', 'LB2', 'LB2', make(2, 'LB', 2), const [0, 1]),
      _phase('LB3', 'LB3', 'LB3', make(2, 'LB', 3), const [null, null]),
      _phase('WB3', 'WB3', 'WB3', make(1, 'WB', 3), const [null]),
      _phase('LB4', 'LB4', 'LB4', make(1, 'LB', 4), const [null]),
      _phase(
        BracketRoundsPhase.finalsKey,
        'Grand Final',
        'Grand Final',
        make(1, 'Grand Final', 5),
        const [null],
        kind: BracketRoundsPhaseKind.finals,
      ),
    ],
    initialPhaseIndex: 0,
  );
}

void main() {
  setUpAll(loadBracketRedesignFonts);

  testWidgets('abre na fase inicial, com o jogo do atleta em foco', (
    tester,
  ) async {
    await pumpBracketFrame(tester, _view(_rounds()));
    await _settle(tester);

    expect(_isSelected(tester, 'ko-2'), isTrue);
    expect(tester.getTopLeft(_card('m25')).dx, 16);
    expect(find.text('SEU JOGO COMEÇA EM 25 MIN'), findsOneWidget);
    expect(_fabOpacity(tester), 0);
    await _shot(tester, 'rounds_quartas');
  });

  testWidgets('a fatia fica no meio do par que a alimenta', (tester) async {
    await pumpBracketFrame(tester, _view(_rounds()));
    await _settle(tester);

    double middle(String a, String b) =>
        (tester.getRect(_card(a)).top + tester.getRect(_card(b)).bottom) / 2;
    expect(
      tester.getCenter(_card('m29')).dy,
      moreOrLessEquals(middle('m25', 'm26'), epsilon: 3),
    );
    expect(
      tester.getCenter(_card('m30')).dy,
      moreOrLessEquals(middle('m27', 'm28'), epsilon: 1),
    );

    await tester.tap(_rail('ko-1'));
    await _settle(tester);
    expect(
      tester.getCenter(_card('m26')).dy,
      moreOrLessEquals(middle('m19', 'm20'), epsilon: 1),
    );
  });

  testWidgets('arrastar troca de fase, sem saltos, e o trilho acompanha', (
    tester,
  ) async {
    await pumpBracketFrame(tester, _view(_rounds()));
    await _settle(tester);

    final gesture = await tester.startGesture(const Offset(330, 480));
    await gesture.moveBy(const Offset(-20, 0));
    await tester.pump();
    var y = tester.getCenter(_card('m30')).dy;
    for (var i = 0; i < 15; i++) {
      await gesture.moveBy(const Offset(-10, 0));
      await tester.pump(const Duration(milliseconds: 16));
      final next = tester.getCenter(_card('m30')).dy;
      expect((next - y).abs(), lessThan(24), reason: 'passo $i');
      y = next;
    }
    await _shot(tester, 'rounds_mid_swipe');
    await gesture.moveBy(const Offset(-60, 0));
    await gesture.up();
    await _settle(tester);

    expect(_isSelected(tester, 'ko-3'), isTrue);
    expect(_isSelected(tester, 'ko-2'), isFalse);
    expect(tester.getTopLeft(_card('m29')).dx, moreOrLessEquals(16));
    expect(_fabOpacity(tester), 1);
    await _shot(tester, 'rounds_semi');
  });

  testWidgets('o jogo do atleta cresce para o destaque ao chegar', (
    tester,
  ) async {
    await pumpBracketFrame(tester, _view(_rounds(initial: 0)));
    await _settle(tester);
    var height = tester.getSize(_card('m25')).height;
    final gesture = await tester.startGesture(const Offset(330, 480));
    for (var i = 0; i < 32; i++) {
      await gesture.moveBy(const Offset(-10, 0));
      await tester.pump(const Duration(milliseconds: 16));
      final next = tester.getSize(_card('m25')).height;
      expect(next - height, inInclusiveRange(-0.01, 8));
      height = next;
      if (i == 13) await _shot(tester, 'rounds_mid_arrival_a');
      if (i == 19) await _shot(tester, 'rounds_mid_arrival_b');
    }
    await gesture.up();
    await _settle(tester);
    expect(find.text('SEU JOGO COMEÇA EM 25 MIN'), findsOneWidget);
  });

  testWidgets('um impulso curto já vira a página', (tester) async {
    await pumpBracketFrame(tester, _view(_rounds()));
    await _settle(tester);
    await tester.flingFrom(const Offset(120, 480), const Offset(90, 0), 900);
    await _settle(tester);
    expect(_isSelected(tester, 'ko-1'), isTrue);
  });

  testWidgets('tocar no trilho leva à fase', (tester) async {
    await pumpBracketFrame(tester, _view(_rounds()));
    await _settle(tester);
    expect(tester.getSize(_rail('ko-1')).height, greaterThanOrEqualTo(44));

    await tester.tap(_rail('ko-1'));
    await _settle(tester);
    expect(_isSelected(tester, 'ko-1'), isTrue);
    expect(tester.getTopLeft(_card('m17')).dx, moreOrLessEquals(16));
    await _shot(tester, 'rounds_oitavas');

    await tester.tap(_rail(BracketRoundsPhase.finalsKey));
    await _settle(tester);
    expect(_isSelected(tester, BracketRoundsPhase.finalsKey), isTrue);
    expect(tester.getSize(_card('m32')).width, 358);
  });

  testWidgets('a rolagem vertical acompanha a troca de fase e volta', (
    tester,
  ) async {
    await pumpBracketFrame(
      tester,
      _view(_rounds(initial: 0)),
      size: const Size(390, 640),
    );
    await _settle(tester);
    await tester.dragFrom(const Offset(200, 380), const Offset(0, -260));
    await _settle(tester);
    final before = tester.getTopLeft(_card('m22')).dy;
    await _shot(tester, 'rounds_oitavas_scrolled');

    await tester.dragFrom(const Offset(330, 300), const Offset(-240, 0));
    await _settle(tester);
    expect(_isSelected(tester, 'ko-2'), isTrue);
    // Quem olhava o fim das Oitavas continua vendo a metade de baixo.
    expect(tester.getCenter(_card('m27')).dy, inInclusiveRange(0, 560));

    await tester.dragFrom(const Offset(60, 300), const Offset(240, 0));
    await _settle(tester);
    expect(
      tester.getTopLeft(_card('m22')).dy,
      moreOrLessEquals(before, epsilon: 1),
    );
  });

  testWidgets('toque no card abre a partida; na fatia, traz a fase', (
    tester,
  ) async {
    final opened = <String>[];
    await pumpBracketFrame(tester, _view(_rounds(), onOpen: opened.add));
    await _settle(tester);

    await tester.tap(_card('m26'));
    await tester.pump();
    expect(opened, ['m26']);

    await tester.tapAt(Offset(375, tester.getCenter(_card('m30')).dy));
    await _settle(tester);
    expect(opened, ['m26']);
    expect(_isSelected(tester, 'ko-3'), isTrue);
    await tester.tap(_card('m30'));
    await tester.pump();
    expect(opened, ['m26', 'm30']);
  });

  testWidgets('"Meu jogo" leva à fase do atleta e some', (tester) async {
    await pumpBracketFrame(tester, _view(_rounds(initial: 3)));
    await _settle(tester);
    expect(_fabOpacity(tester), 1);
    await tester.tap(find.text('Meu jogo · Quartas'));
    await _settle(tester);
    expect(_isSelected(tester, 'ko-2'), isTrue);
    expect(_fabOpacity(tester), 0);
  });

  testWidgets('foco inicial abre na fase, com o jogo visível e destacado', (
    tester,
  ) async {
    await pumpBracketFrame(
      tester,
      _view(_rounds(), focus: 'm24'),
      size: const Size(390, 640),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(_isSelected(tester, 'ko-1'), isTrue);
    expect(tester.getRect(_card('m24')).bottom, lessThan(560));
    expect(find.byKey(const ValueKey('bracket-focus-ring')), findsOneWidget);
    await _shot(tester, 'rounds_focus');
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(find.byKey(const ValueKey('bracket-focus-ring')), findsNothing);
  });

  testWidgets('dado novo mantém a fase, mesmo se surgir uma antes', (
    tester,
  ) async {
    await pumpBracketFrame(tester, _view(_rounds()));
    await _settle(tester);
    await tester.tap(_rail('ko-3'));
    await _settle(tester);

    await pumpBracketFrame(tester, _view(_rounds()));
    await _settle(tester);
    expect(_isSelected(tester, 'ko-3'), isTrue);

    final grown = _rounds(before: [_groups()]);
    await pumpBracketFrame(tester, _view(grown, cards: _cardsOf(grown)));
    await _settle(tester);
    expect(_isSelected(tester, 'ko-3'), isTrue);
    expect(tester.getTopLeft(_card('m29')).dx, moreOrLessEquals(16));
  });

  testWidgets('grupos: cabeçalho por grupo e placar com parciais', (
    tester,
  ) async {
    final rounds = _rounds(before: [_groups()], initial: 0);
    await pumpBracketFrame(tester, _view(rounds, cards: _cardsOf(rounds)));
    await _settle(tester);
    expect(find.text('Grupo A'), findsOneWidget);
    expect(find.text('Grupo B'), findsOneWidget);
    await _shot(tester, 'rounds_grupos');

    // No fim da rolagem nenhum card fica sob o atalho.
    await tester.dragFrom(const Offset(200, 600), const Offset(0, -900));
    await _settle(tester);
    expect(_fabOpacity(tester), 1);
    expect(
      tester.getRect(_card('x9')).bottom,
      lessThanOrEqualTo(
        tester.getRect(find.byKey(const ValueKey('bracket-my-match'))).top - 20,
      ),
    );
    await _shot(tester, 'rounds_grupos_fim');
  });

  testWidgets('dupla eliminação: sem fiação, trilho rolável e árvore', (
    tester,
  ) async {
    var tree = 0;
    final rounds = _doubleElim();
    await pumpBracketFrame(
      tester,
      _view(rounds, cards: _cardsOf(rounds), onTree: () => tree++),
    );
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('bracket-open-interactive')));
    expect(tree, 1);

    await tester.tap(_rail('LB2'));
    await _settle(tester);
    await _shot(tester, 'rounds_double_elim');

    for (var i = 0; i < 4; i++) {
      await tester.flingFrom(
          const Offset(330, 400), const Offset(-120, 0), 900);
      await _settle(tester);
    }
    expect(_isSelected(tester, BracketRoundsPhase.finalsKey), isTrue);
    // O trilho rolou sozinho até a pílula ativa.
    expect(
      tester.getRect(_rail(BracketRoundsPhase.finalsKey)).right,
      lessThanOrEqualTo(320),
    );
    await _shot(tester, 'rounds_double_elim_final');
  });

  testWidgets('espectador: sem "Meu jogo"', (tester) async {
    await pumpBracketFrame(
      tester,
      _view(_rounds(spectator: true), teams: const {}),
    );
    await _settle(tester);
    expect(find.byKey(const ValueKey('bracket-my-match')), findsNothing);
    expect(find.textContaining('SEU'), findsNothing);
    await _shot(tester, 'rounds_spectator');
  });

  testWidgets('torneio encerrado: título na página de decisão', (
    tester,
  ) async {
    const scenario = BracketSampleScenario.champion;
    await pumpBracketFrame(
      tester,
      _view(
        _rounds(scenario: scenario),
        cards: bracketSampleCardsById(scenario: scenario),
      ),
    );
    await _settle(tester);
    expect(find.text('Venceu a final'), findsOneWidget);
    await _shot(tester, 'rounds_final_done');
    await tester.tap(_rail('ko-3'));
    await _settle(tester);
    await _shot(tester, 'rounds_semi_done');
  });

  testWidgets('chave vazia tem estado próprio', (tester) async {
    await pumpBracketFrame(
      tester,
      _view(const BracketRounds(phases: [], initialPhaseIndex: 0)),
    );
    await tester.pumpAndSettle();
    expect(find.text('A chave ainda não saiu'), findsOneWidget);
    await _shot(tester, 'rounds_empty');
  });

  testWidgets('320 de largura, texto 1.3 e nomes longos sem estouro', (
    tester,
  ) async {
    final rounds = _rounds(before: [_groups()]);
    const long = 'Vasconcelos Albuquerque / Montenegro Cavalcanti';
    final cards = {
      for (final e in _cardsOf(rounds).entries)
        e.key: TournamentMatchCardViewModel(
          match: e.value.match,
          teamA: TournamentMatchCardTeamViewModel(
            displayName: long,
            players: e.value.teamA.players,
          ),
          teamB: e.value.teamB,
        ),
    };
    for (final scale in [1.0, 1.3]) {
      await pumpBracketFrame(
        tester,
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: _view(rounds, cards: cards, onTree: () {}),
          ),
        ),
        size: const Size(320, 640),
      );
      await _settle(tester);
      for (final phase in rounds.phases) {
        await tester.ensureVisible(_rail(phase.key));
        await tester.pump();
        await tester.tap(_rail(phase.key));
        await _settle(tester);
        expect(tester.takeException(), isNull);
        await _shot(tester, 'rounds_320_${scale}_${phase.shortLabel}');
      }
    }
  });

  testWidgets('sem horário, sem quadra, cancelada e sem card enriquecido', (
    tester,
  ) async {
    final rounds = BracketRounds(
      phases: [
        _phase('ko-1', 'Quartas de final', 'Quartas', [
          _simple(1, a: _names[0], b: _names[1]),
          _simple(2, a: _names[2], b: _names[3], canceled: true),
          _simple(3, a: _names[4], b: 'Vencedor Jogo #9'),
        ], const [
          null,
          null,
          null
        ]),
      ],
      initialPhaseIndex: 0,
    );
    await pumpBracketFrame(tester, _view(rounds, cards: const {}));
    await _settle(tester);
    expect(find.text('A DEFINIR'), findsWidgets);
    expect(find.text('CANCELADA'), findsOneWidget);
    expect(find.text('Vencedor Jogo #9'), findsOneWidget);
    await _shot(tester, 'rounds_incompleta');
  });

  testWidgets('jogo do atleta ao vivo e fase com 16 partidas', (tester) async {
    // #26 está ao vivo: aqui o atleta é a dupla dela.
    final base = _rounds();
    final long = [
      for (var i = 0; i < 16; i++)
        _simple(200 + i, a: _names[i % 6], b: _names[(i + 1) % 6]),
    ];
    final rounds = BracketRounds(
      phases: [
        _phase('ko-0', '32 avos de final', '32 avos', long, [
          for (var i = 0; i < 16; i++) i ~/ 2,
        ]),
        ...base.phases,
      ],
      initialPhaseIndex: 2,
      athleteMatchId: 'm26',
    );
    await pumpBracketFrame(
      tester,
      _view(rounds, cards: _cardsOf(rounds), teams: const {'team-leal-duarte'}),
    );
    await _settle(tester);
    expect(find.text('SEU JOGO, AO VIVO · QUADRA 1'), findsOneWidget);
    // Sobra largura no card: o nome curto não pode sair com reticências.
    final name = tester.renderObject<RenderParagraph>(
      find.descendant(of: _card('m26'), matching: find.text('Leal / Duarte')),
    );
    expect(name.didExceedMaxLines, isFalse);
    await _shot(tester, 'rounds_live_mine');

    await tester.tap(_rail('ko-0'));
    await _settle(tester);
    await tester.dragFrom(const Offset(200, 600), const Offset(0, -500));
    await _settle(tester);
    expect(tester.takeException(), isNull);
    expect(
      tester.getCenter(_card('m22')).dy,
      moreOrLessEquals(
        (tester.getCenter(_card('x210')).dy +
                tester.getCenter(_card('x211')).dy) /
            2,
        epsilon: 1,
      ),
    );
    await _shot(tester, 'rounds_32avos_scrolled');
  });

  testWidgets('"reduzir movimento": a troca é imediata', (tester) async {
    await pumpBracketFrame(
      tester,
      Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: _view(_rounds()),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(_rail('ko-3'));
    await tester.pump();
    await tester.pump();
    expect(tester.getTopLeft(_card('m29')).dx, moreOrLessEquals(16));
  });

  testWidgets('rodadas de verdade, montadas pelo domínio', (tester) async {
    final rounds = buildBracketRounds(
      categoryMatches: bracketSampleMatches(),
      athleteTeamIds: _me,
    );
    // Mesma chave que os outros testes montam à mão.
    Object shape(BracketRounds r) => [
          r.initialPhaseIndex,
          r.athleteMatchId,
          for (final p in r.phases)
            [
              p.label,
              p.shortLabel,
              p.kind,
              p.status,
              p.advanceIndex,
              [for (final m in p.matches) m.id],
            ],
        ];
    expect(shape(rounds), shape(_rounds()));

    await pumpBracketFrame(tester, _view(rounds));
    await _settle(tester);
    expect(_isSelected(tester, rounds.phases[1].key), isTrue);
    expect(find.text('Quartas de final'), findsOneWidget);
    expect(find.text('SEU JOGO COMEÇA EM 25 MIN'), findsOneWidget);
    for (final (next, a, b) in [('m29', 'm25', 'm26'), ('m30', 'm27', 'm28')]) {
      expect(
        tester.getCenter(_card(next)).dy,
        moreOrLessEquals(
          (tester.getRect(_card(a)).top + tester.getRect(_card(b)).bottom) / 2,
          epsilon: 3,
        ),
      );
    }
    await _shot(tester, 'rounds_real_quartas');

    await tester.tap(_rail(BracketRoundsPhase.finalsKey));
    await _settle(tester);
    expect(tester.getTopLeft(_card('m32')).dx, moreOrLessEquals(16));
    expect(find.text('Título e 3º lugar'), findsOneWidget);
    await _shot(tester, 'rounds_real_final');
  });

  for (final (name, theme) in [
    ('rounds_final', AppTheme.dark),
    ('rounds_final_page_light', AppTheme.light),
  ]) {
    testWidgets('a luz da final não deixa emenda na borda: $name', (
      tester,
    ) async {
      await pumpBracketFrame(
        tester,
        _underHeader(_view(_rounds(initial: 2)), theme: theme),
      );
      await _settle(tester);
      final gesture = await tester.startGesture(const Offset(330, 600));
      await gesture.moveBy(const Offset(-20, 0));
      for (var i = 0; i < 15; i++) {
        await gesture.moveBy(const Offset(-10, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(await _seam(tester), lessThanOrEqualTo(2));
      await _shot(tester, '${name}_mid');
      await gesture.up();
      await _settle(tester);
      expect(_isSelected(tester, BracketRoundsPhase.finalsKey), isTrue);
      expect(await _seam(tester, side: true), lessThanOrEqualTo(2));
      await _shot(tester, name);
    });
  }

  testWidgets('tablet: duas fases inteiras, foco e toque', (tester) async {
    final opened = <String>[];
    await pumpBracketFrame(
      tester,
      _view(_rounds(), onOpen: opened.add),
      size: const Size(768, 1024),
    );
    await _settle(tester);

    // Quartas em foco à esquerda, Semi inteira ao lado, no meio dos pares.
    expect(tester.getRect(_card('m25')).left, 16);
    expect(tester.getRect(_card('m25')).width, inInclusiveRange(340, 400));
    expect(tester.getRect(_card('m29')).right, lessThanOrEqualTo(768 - 16));
    for (final (next, a, b) in [('m29', 'm25', 'm26'), ('m30', 'm27', 'm28')]) {
      expect(
        tester.getCenter(_card(next)).dy,
        moreOrLessEquals(
          (tester.getRect(_card(a)).top + tester.getRect(_card(b)).bottom) / 2,
          epsilon: 3,
        ),
      );
    }
    // Trilho com largura máxima, centralizado.
    final first = tester.getRect(_rail('ko-1'));
    final last = tester.getRect(_rail(BracketRoundsPhase.finalsKey));
    expect(last.right - first.left, lessThanOrEqualTo(520));
    expect((first.left + last.right) / 2, moreOrLessEquals(384, epsilon: 1));
    await _shot(tester, 'rounds_tablet_quartas');

    // Fase inteira à vista: o toque abre a partida, sem mexer no foco.
    await tester.tap(_card('m29'));
    await _settle(tester);
    expect(opened, ['m29']);
    expect(_isSelected(tester, 'ko-2'), isTrue);

    // Um arrasto anda exatamente uma fase.
    final stride =
        tester.getRect(_card('m29')).left - tester.getRect(_card('m25')).left;
    await tester.dragFrom(const Offset(600, 850), const Offset(-250, 0));
    await _settle(tester);
    expect(_isSelected(tester, 'ko-3'), isTrue);
    expect(tester.getRect(_card('m29')).left, moreOrLessEquals(16));
    expect(tester.getRect(_card('m32')).left, moreOrLessEquals(16 + stride));
    // O jogo do atleta saiu pela esquerda: o atalho aparece.
    expect(_fabOpacity(tester), 1);

    // Última fase: só o foco anda; a Semi continua inteira à esquerda.
    final semi = tester.getRect(_card('m29'));
    await tester.dragFrom(const Offset(600, 850), const Offset(-250, 0));
    await _settle(tester);
    expect(_isSelected(tester, BracketRoundsPhase.finalsKey), isTrue);
    expect(tester.getRect(_card('m29')), semi);
    expect(tester.getRect(_card('m32')).right, lessThanOrEqualTo(768 - 16));
    await _shot(tester, 'rounds_tablet_final');

    await tester.tap(find.byKey(const ValueKey('bracket-my-match')));
    await _settle(tester);
    expect(_isSelected(tester, 'ko-2'), isTrue);
    expect(_fabOpacity(tester), 0);
  });

  testWidgets('telas largas: nada estoura e a chave não sobra vazia', (
    tester,
  ) async {
    for (final size in const [
      Size(600, 960),
      Size(844, 390),
      Size(1024, 768),
      Size(1366, 1024),
    ]) {
      final rounds = _rounds(before: [_groups()], initial: 1);
      await pumpBracketFrame(
        tester,
        KeyedSubtree(
          key: ValueKey(size),
          child: _view(rounds, cards: _cardsOf(rounds), onTree: () {}),
        ),
        size: size,
      );
      await _settle(tester);
      final name = 'rounds_wide_${size.width.toInt()}';
      await _shot(tester, '${name}_oitavas');
      await tester.tap(_rail(BracketRoundsPhase.finalsKey));
      await _settle(tester);
      expect(tester.takeException(), isNull, reason: '$size');
      expect(
        tester.getRect(_card('m32')).right,
        inInclusiveRange(size.width * 0.7, size.width - 16),
        reason: '$size',
      );
      await _shot(tester, '${name}_final');
    }
  });

  testWidgets('tema claro', (tester) async {
    await pumpBracketFrame(
      tester,
      Theme(
        data: AppTheme.light,
        child: Builder(
          builder: (context) => ColoredBox(
            color: Theme.of(context).scaffoldBackgroundColor,
            child: _view(_rounds()),
          ),
        ),
      ),
    );
    await _settle(tester);
    await _shot(tester, 'rounds_light');
    await tester.tap(_rail(BracketRoundsPhase.finalsKey));
    await _settle(tester);
    await _shot(tester, 'rounds_light_final');
  });

  group('geometria', () {
    BracketRoundsColumnSpec column(int n, double h, List<int?> advance) =>
        BracketRoundsColumnSpec(
          restHeights: List.filled(n, h),
          peekHeights: List.filled(n, h),
          leads: List.filled(n, 0),
          advance: advance,
        );

    test('par mais baixo que o próximo card abre espaço, sem sobrepor', () {
      final rests = computeBracketRoundsRests([
        column(3, 60, const [0, 1, 1]),
        column(2, 100, const [null, null]),
      ]);
      final (:current, :next) = (
        current: rests[0].current,
        next: rests[0].next,
      );
      expect(next[0].center, current[0].center);
      expect(next[1].center, (current[1].top + current[2].bottom) / 2);
      expect(next[1].top, greaterThanOrEqualTo(next[0].bottom));
    });

    test('quem entra direto na fase seguinte não desalinha os vizinhos', () {
      final rest = computeBracketRoundsRests([
        column(2, 60, const [1, 3]),
        column(4, 100, const [null, null, null, null]),
      ]).first;
      expect(rest.next[1].center, rest.current[0].center);
      expect(rest.next[3].center, rest.current[1].center);
      for (var i = 1; i < 4; i++) {
        expect(rest.next[i].top, greaterThanOrEqualTo(rest.next[i - 1].bottom));
      }
    });

    test('fiação cruzada ou fora da lista cai na lista simples', () {
      for (final advance in [
        const [1, 0],
        const [0, 9],
      ]) {
        final rest = computeBracketRoundsRests([
          column(2, 60, advance),
          column(2, 100, const [null, null]),
        ]).first;
        expect([for (final s in rest.next) s.top], [0, 100]);
      }
    });
  });
}
