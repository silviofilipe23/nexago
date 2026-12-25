import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_group_standings_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/sections/focus_grupo_section.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/widgets/focus_group_cards.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/widgets/focus_standings_ribbons.dart';

import 'focus_passe_fixtures.dart';
import 'focus_passe_grupo_fixtures.dart';

const _pill = Key('focus-primary-action');

Finder _ribbon(String id) => find.byKey(ValueKey('focus-standing-$id'));
Finder _tab(String letter) => find.byKey(ValueKey('focus-group-tab-$letter'));

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  final others = [
    ...otherGroup('A', from: 20),
    ...otherGroup('C', from: 30),
    ...otherGroup('D', from: 40),
  ];
  final live = groupGame(
    'C1',
    'C2',
    number: 70,
    pool: 'C',
    status: 'In Progress',
    sets: const [(14, 11)],
    court: '1',
  );

  testWidgets('decide na última: veredito, picote, cenários e quadra', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpGrupo(tester, [...grupoB(), ...others]);

    expect(find.text('Vença e\nvocê avança.'), findsOneWidget);
    expect(find.text('2 de 3 rodadas', findRichText: true), findsOneWidget);
    expect(find.text('Avança em 2º'), findsOneWidget);
    expect(find.text('Fica fora'), findsOneWidget);
    expect(
      tester.getSemantics(_ribbon(myTeam)),
      isSemantics(
        label:
            '2º, Lucas e Caio, você, 1 vitória, 1 derrota, sets 3 a 2, '
            'saldo de pontos 4, 88 feitos e 84 tomados, '
            '2 pontos na classificação',
        isButton: true,
        hasExpandedState: true,
        isExpanded: false,
      ),
    );

    // O picote fica entre o 2º e o 3º.
    final cut = tester.getCenter(find.text('avançam 2')).dy;
    expect(cut, greaterThan(tester.getBottomLeft(_ribbon(myTeam)).dy - 1));
    expect(cut, lessThan(tester.getTopLeft(_ribbon('rl')).dy));

    expect(
      tester.getSemantics(find.byKey(_pill)),
      isSemantics(label: 'Como chegar na quadra 3', isButton: true),
    );
    semantics.dispose();
  });

  testWidgets('outros jogos pendentes: não promete a vaga', (tester) async {
    await pumpGrupo(tester, grupoB(othersDone: false));

    expect(find.text('Dois avançam.'), findsOneWidget);
    expect(find.text('Em aberto'), findsNWidgets(2));
    // Grupo único: sem pílula de troca, o nome fica no lugar dela.
    expect(find.text('Grupo B'), findsOneWidget);
    expect(_tab('B'), findsNothing);
  });

  testWidgets('classificado: sem cenários e sem pílula', (tester) async {
    await pumpGrupo(tester, grupoB(mine: const [(21, 15), (21, 12)]));

    expect(find.text('Você avançou para o mata-mata.'), findsOneWidget);
    expect(find.byType(FocusScenarioCards), findsNothing);
    expect(find.byKey(_pill), findsNothing);
  });

  testWidgets('fora no grupo: diz a posição e quem passava', (tester) async {
    await pumpGrupo(tester, grupoB(mine: const [(15, 21), (12, 21)]));

    expect(find.text('Dois avançam.'), findsOneWidget);
    expect(
      find.text('Grupo encerrado em 3º. Passavam os 2 primeiros.'),
      findsOneWidget,
    );
  });

  testWidgets('jogou tudo e espera o grupo: posição parcial', (tester) async {
    await pumpGrupo(
      tester,
      grupoB(othersDone: false, mine: const [(21, 15), (21, 12)]),
    );

    expect(
      find.text(
        'Você está em 2º. Falta 1 partida no grupo — avançam os 2 primeiros.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('vagas extras: dois picotes e a nota da colocação disputada', (
    tester,
  ) async {
    await pumpGrupo(tester, [
      ...grupoB(mine: const [(15, 21), (12, 21)]),
      ...otherGroup('A', from: 20, done: false),
    ], tournament: grupoTournament(qualifiers: 3, extra: 1));

    expect(find.text('avançam 2'), findsOneWidget);
    expect(find.text('+ o melhor 3º'), findsOneWidget);
    expect(
      find.textContaining('A vaga dos 3ºs sai da comparação'),
      findsOneWidget,
    );
  });

  testWidgets('melhores campanhas: nenhum picote nem promessa', (tester) async {
    await pumpGrupo(tester, grupoB(), tournament: grupoTournament(overall: 8));

    expect(find.text('8 melhores campanhas avançam.'), findsOneWidget);
    expect(find.textContaining('avançam 2'), findsNothing);
    expect(find.textContaining('você avança'), findsNothing);
    expect(
      find.text('A vaga sai da classificação geral entre os grupos.'),
      findsOneWidget,
    );
  });

  testWidgets('trocar de grupo pela pílula e pelo arrasto', (tester) async {
    await pumpGrupo(tester, [...grupoB(), ...others]);

    await tester.tap(_tab('C'));
    await tester.pumpAndSettle();
    expect(_ribbon('C1'), findsOneWidget);
    expect(_ribbon(myTeam), findsNothing);
    // O veredito é do atleta: não pode ficar em cima da tabela dos outros.
    expect(find.text('Dois avançam.'), findsOneWidget);
    expect(find.byType(FocusScenarioCards), findsNothing);

    await tester.fling(_ribbon('C1'), const Offset(250, 0), 1000);
    await tester.pumpAndSettle();
    expect(_ribbon(myTeam), findsOneWidget);
    expect(find.text('Vença e\nvocê avança.'), findsOneWidget);
  });

  testWidgets('espiar outro grupo não muda a quadra; voltar devolve tudo', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    void expectMyCourt() => expect(
      tester.getSemantics(find.byKey(_pill)),
      isSemantics(label: 'Como chegar na quadra 3', isButton: true),
    );
    // Vaga extra em disputa: o único arranjo com nota E cartões na tela. O
    // grupo A tem jogo marcado em outra quadra, que não pode virar a do atleta.
    await pumpGrupo(tester, [
      ...grupoB(),
      ...otherGroup('A', from: 20),
      groupGame('A1', 'A2', number: 50, round: 4, pool: 'A', court: 'Quadra 7'),
    ], tournament: grupoTournament(extra: 1));
    final note = find.textContaining('A vaga dos 2ºs sai da comparação');

    expect(note, findsOneWidget);
    expect(find.text('VENCE'), findsOneWidget);
    expect(find.text('PERDE'), findsOneWidget);
    expectMyCourt();

    await tester.tap(_tab('A'));
    await tester.pumpAndSettle();
    expect(_ribbon('A1'), findsOneWidget);
    expect(note, findsNothing);
    expect(find.text('VENCE'), findsNothing);
    expect(find.text('PERDE'), findsNothing);
    expectMyCourt();

    await tester.tap(_tab('B'));
    await tester.pumpAndSettle();
    expect(note, findsOneWidget);
    expect(find.text('VENCE'), findsOneWidget);
    expect(find.text('PERDE'), findsOneWidget);
    expectMyCourt();
    semantics.dispose();
  });

  testWidgets('a fita abre com o que falta, uma por vez', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpGrupo(tester, [...grupoB(), ...others]);
    Finder detail(String text) => find.text(text, findRichText: true);
    final closed = tester.getSize(_ribbon(myTeam)).height;

    expect(detail('PTS 2'), findsNothing);
    expect(find.textContaining('PTS'), findsNothing);

    await tester.tap(_ribbon(myTeam));
    await tester.pumpAndSettle();
    expect(detail('PONTOS 88–84'), findsOneWidget);
    expect(detail('PTS 2'), findsOneWidget);
    expect(find.textContaining('PTS pontos na classificação'), findsOneWidget);
    expect(tester.getSize(_ribbon(myTeam)).height, greaterThan(closed));
    expect(
      tester.getSemantics(_ribbon(myTeam)),
      isSemantics(hasExpandedState: true, isExpanded: true),
    );

    // Trocar: a do líder abre e a do atleta fecha.
    await tester.tap(_ribbon('bd'));
    await tester.pumpAndSettle();
    expect(detail('PONTOS 88–84'), findsNothing);
    expect(detail('PTS 6'), findsOneWidget);
    expect(tester.getSize(_ribbon(myTeam)).height, closed);

    await tester.tap(_ribbon('bd'));
    await tester.pumpAndSettle();
    expect(find.textContaining('PTS'), findsNothing);

    // Espiar outro grupo fecha o que estava aberto.
    await tester.tap(_ribbon(myTeam));
    await tester.pumpAndSettle();
    await tester.tap(_tab('C'));
    await tester.pumpAndSettle();
    await tester.tap(_tab('B'));
    await tester.pumpAndSettle();
    expect(find.textContaining('PTS'), findsNothing);
    semantics.dispose();
  });

  for (final still in [true, false]) {
    testWidgets('abrir uma fita atrás da pílula rola até o detalhe'
        '${still ? ' (sem animações)' : ''}', (tester) async {
      await pumpGrupo(
        tester,
        [...grupoB(), ...others],
        size: const Size(320, 640),
        disableAnimations: still,
      );
      // A última fita com o começo ainda à mostra acima da pílula.
      final pillTop = tester.getTopLeft(find.byKey(_pill)).dy;
      final id = [
        'tg',
        'rl',
        myTeam,
        'bd',
      ].firstWhere((id) => tester.getTopLeft(_ribbon(id)).dy + 16 < pillTop);
      await tester.tapAt(tester.getTopLeft(_ribbon(id)) + const Offset(60, 12));
      // O halo da casca nunca para: `pumpAndSettle` só serve sem animações.
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 30));
      }

      expect(
        tester
            .getBottomLeft(
              find.textContaining('PTS ', findRichText: true).first,
            )
            .dy,
        lessThan(tester.getTopLeft(find.byKey(_pill)).dy),
      );
    });
  }

  testWidgets('a fita cresce animada, e na hora sem animações', (tester) async {
    for (final still in [false, true]) {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: still),
            child: const Scaffold(body: SingleChildScrollView(child: _One())),
          ),
        ),
      );
      final closed = tester.getSize(_ribbon('x')).height;
      await tester.tap(_ribbon('x'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      final during = tester.getSize(_ribbon('x')).height;
      await tester.pump(const Duration(milliseconds: 400));
      final open = tester.getSize(_ribbon('x')).height;

      expect(open, greaterThan(closed));
      expect(during, still ? open : inExclusiveRange(closed, open));
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('muitos grupos: a pílula abre rolada até o do atleta', (
    tester,
  ) async {
    await pumpGrupo(tester, [
      for (final (i, g) in ['A1', 'A2', 'A3', 'A4', 'A5', 'A6', 'A7'].indexed)
        ...otherGroup(g, from: 100 + i * 10),
      ...grupoB(),
    ], size: const Size(320, 700));

    final tab = tester.getRect(_tab('B'));
    expect(tab.left, greaterThanOrEqualTo(20));
    expect(tab.right, lessThanOrEqualTo(300));

    // E rola com o dedo até o primeiro.
    expect(tester.getRect(_tab('A1')).right, lessThan(20));
    await tester.drag(_tab('B'), const Offset(600, 0));
    await tester.pumpAndSettle();
    expect(tester.getRect(_tab('A1')).left, greaterThanOrEqualTo(20));
  });

  testWidgets('cruzamento e ao vivo na categoria', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpGrupo(tester, [
      ...grupoB(),
      ...grupoCrossing(),
      live,
    ], size: const Size(390, 1600));

    expect(find.text('CRUZAMENTO NO MATA-MATA'), findsOneWidget);
    // Menor colocação à esquerda, mesmo quando o gerador inverteu os lados.
    expect(
      find.bySemanticsLabel('1º Grupo B contra 2º Grupo A'),
      findsOneWidget,
    );
    expect(find.textContaining('contra 1º Grupo A'), findsOneWidget);
    expect(find.text('AO VIVO NA CATEGORIA'), findsOneWidget);
    expect(find.text('GRUPO C · QUADRA 1'), findsOneWidget);
    semantics.dispose();
  });

  group('todos contra todos com disputa de 3º', () {
    testWidgets('perder não é "fica fora"', (tester) async {
      await pumpGrupo(tester, allPlayAll(), size: const Size(390, 1400));

      expect(find.text('Fica fora'), findsNothing);
      expect(find.text('Termina em 3º'), findsOneWidget);
      expect(
        find.text('Disputa de 3º lugar contra 4º Grupo B'),
        findsOneWidget,
      );
      // Cada confronto com a sua fase: 3º × 4º não é a final.
      expect(find.text('FINAL'), findsOneWidget);
      expect(find.text('3º LUGAR'), findsOneWidget);
    });

    testWidgets('grupo encerrado em 3º diz o jogo que ainda tem', (
      tester,
    ) async {
      await pumpGrupo(tester, allPlayAll(mine: const [(21, 15), (21, 15)]));
      expect(
        find.text(
          'Grupo encerrado em 3º. '
          'Você ainda joga: disputa de 3º lugar contra 4º Grupo B.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Passavam'), findsNothing);
    });
  });

  testWidgets('grupo ímpar do gerador: a rodada que falta aparece', (
    tester,
  ) async {
    await pumpGrupo(
      tester,
      generatedGroup(
        const [myTeam, 'rl', 'bd'],
        results: const {
          1: [(15, 21), (15, 21)],
          2: [(15, 21), (15, 21)],
        },
      ),
    );
    expect(find.text('Vença e\nvocê avança.'), findsOneWidget);
    expect(find.text('2 de 3 rodadas', findRichText: true), findsOneWidget);
  });

  testWidgets('jogo cancelado: o título não afirma o avanço', (tester) async {
    await pumpGrupo(tester, groupWithCanceled());
    expect(find.text('Você avançou para o mata-mata.'), findsNothing);
    expect(find.text('Dois avançam.'), findsOneWidget);
    expect(find.textContaining('Grupo encerrado em 1º.'), findsOneWidget);
    expect(find.text('2 de 3 rodadas', findRichText: true), findsOneWidget);

    // Nem promete com o jogo do atleta ainda pela frente.
    await tester.pumpWidget(const SizedBox());
    await pumpGrupo(tester, groupWithCanceled(mineDone: false));
    expect(find.textContaining('avança.'), findsNothing);
    expect(find.text('Dois avançam.'), findsOneWidget);
    expect(find.textContaining('Avança em'), findsNothing);
    expect(find.text('Em aberto'), findsNWidgets(2));
  });

  testWidgets('vitória por W.O. perderia a vaga: nem título nem cartão '
      'prometem', (tester) async {
    await pumpGrupo(tester, walkoverTrap());
    expect(find.text('Vença e\nvocê avança.'), findsNothing);
    expect(find.text('Dois avançam.'), findsOneWidget);
    expect(find.text('Avança em 2º'), findsNothing);
    expect(find.text('Em aberto'), findsOneWidget);
    expect(
      find.text('Depende do placar: por W.O. a vaga não é garantida.'),
      findsOneWidget,
    );
    // Perder deixa em último de qualquer forma: o cartão segue afirmando.
    expect(find.text('Fica fora'), findsOneWidget);
  });

  testWidgets('vaga confirmada tem um sinal além da cor', (tester) async {
    final semantics = tester.ensureSemantics();
    Finder check(String id) => find.descendant(
      of: _ribbon(id),
      matching: find.byIcon(Icons.check_rounded),
    );
    await pumpGrupo(tester, grupoB());
    expect(find.byIcon(Icons.check_rounded), findsNothing);
    expect(find.textContaining('vaga confirmada'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await pumpGrupo(tester, grupoB(mine: const [(21, 15), (21, 12)]));
    expect(check(myTeam), findsOneWidget);
    expect(check('bd'), findsOneWidget);
    expect(check('rl'), findsNothing);
    expect(find.textContaining('vaga confirmada'), findsOneWidget);
    expect(
      tester.getSemantics(_ribbon(myTeam)).label,
      endsWith('classificada'),
    );

    // Melhores campanhas: sem picote, só o sinal conta quem já está na chave.
    await tester.pumpWidget(const SizedBox());
    await pumpGrupo(tester, [
      ...grupoB(mine: const [(21, 15), (21, 12)]),
      groupGame(myTeam, 'zz', number: 80, pool: ''),
    ], tournament: grupoTournament(overall: 8));
    expect(check(myTeam), findsOneWidget);
    expect(check('bd'), findsNothing);
    semantics.dispose();
  });

  testWidgets('placar novo numa fita aberta não rola a lista', (tester) async {
    tester.view.physicalSize = const Size(320, 500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    Widget app(String name) => MaterialApp(
      home: Scaffold(
        body: ListView(
          controller: scroll,
          children: [
            const SizedBox(height: 250),
            _One(name: name),
            const SizedBox(height: 900),
          ],
        ),
      ),
    );
    await tester.pumpWidget(app('Ana / Bia'));
    await tester.tap(_ribbon('x'));
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(0), reason: 'o toque revela o detalhe');

    // O atleta volta ao topo; a fita segue aberta, meio atrás da pílula.
    scroll.jumpTo(0);
    await tester.pumpWidget(app('Maria Fernanda Albuquerque / Ana Beatriz'));
    await tester.pumpAndSettle();
    expect(scroll.offset, 0);
  });

  for (final width in [320.0, 390.0, 800.0]) {
    testWidgets('sem overflow em $width px, letra 1.3 e nomes longos', (
      tester,
    ) async {
      const names = {
        myTeam: ['Maria Eduarda', 'Ana Carolina'],
        'rl': ['Maria Fernanda Albuquerque', 'Ana Beatriz Cavalcanti'],
        'bd': ['Equipe Areia e Sol de Aparecida de Goiânia'],
      };
      await pumpGrupo(
        tester,
        [
          groupGame(
            'bd',
            'rl',
            number: 1,
            names: names,
            sets: const [(21, 1), (21, 2)],
          ),
          groupGame(
            myTeam,
            'bd',
            number: 2,
            round: 2,
            names: names,
            sets: const [(1, 21), (2, 21)],
          ),
          groupGame(myTeam, 'rl', number: 3, round: 3, names: names),
          ...others,
          ...grupoCrossing(),
          live,
        ],
        size: Size(width, 2200),
        textScale: 1.3,
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(FocusLiveRibbon), findsOneWidget);
      // Sem quadra marcada não há atalho.
      expect(find.byKey(_pill), findsNothing);

      for (final id in [myTeam, 'rl', 'bd']) {
        await tester.tap(_ribbon(id));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: id);
        expect(
          find.textContaining('PTS ', findRichText: true),
          findsNWidgets(2), // o detalhe e a legenda
        );
      }
    });
  }

  testWidgets('grupo ainda não sorteado', (tester) async {
    await pumpGrupo(tester, others);
    expect(
      find.text('Sua classificação aparece aqui quando o grupo for sorteado.'),
      findsOneWidget,
    );
  });

  group('sem os dados', () {
    Future<void> pump(
      WidgetTester tester,
      Stream<List<TournamentMatchCardViewModel>> stream,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            tournamentMatchCardsProvider('t1').overrideWith((ref) => stream),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: FocusGrupoSection(
                tournament: grupoTournament(),
                categoryId: 'cat',
                athleteTeamIds: const {myTeam},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('carregando não diz que falta sorteio', (tester) async {
      await pump(tester, const Stream.empty());
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.textContaining('sorteado'), findsNothing);
    });

    testWidgets('falhou', (tester) async {
      await pump(tester, Stream.error(StateError('negado')));
      expect(
        find.text('Não foi possível carregar o seu grupo.'),
        findsOneWidget,
      );
    });
  });
}

/// Uma fita sozinha, que abre e fecha.
class _One extends StatefulWidget {
  const _One({this.name = 'Ana / Bia'});

  final String name;

  @override
  State<_One> createState() => _OneState();
}

class _OneState extends State<_One> {
  String? _open;

  @override
  Widget build(BuildContext context) => FocusStandingsRibbons(
    group: TournamentPoolStandingsGroup(
      poolId: 'A',
      poolLabel: 'Grupo A',
      teamCount: 1,
      matchCount: 1,
      isComplete: false,
      rows: [
        TournamentPoolStandingsRow(
          rank: 1,
          teamId: 'x',
          displayName: widget.name,
          wins: 1,
          losses: 0,
          setsWon: 2,
          setsLost: 0,
          gamesWon: 42,
          gamesLost: 30,
          points: 2,
          qualifies: false,
          isAthleteTeam: false,
        ),
      ],
    ),
    playersOf: (_) => const [],
    cuts: const [],
    openTeamId: _open,
    onToggle: (id) => setState(() => _open = _open == id ? null : id),
  );
}
