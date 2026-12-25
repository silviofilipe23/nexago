import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/sections/focus_grupo_section.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/widgets/focus_group_cards.dart';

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
            'saldo de pontos 4, 88 feitos e 84 tomados',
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
