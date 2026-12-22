import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/kob/kob_category.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/kob/kob_phases_panel.dart';

import 'kob_fixtures.dart';
import 'kob_stage_fixtures.dart';

const _names = {'a': 'Ana', 'b': 'Bia', 'c': 'Carla', 'd': 'Duda'};

TournamentCategoryOffer _offer({
  int qualifiers = 0,
  String genderType = 'female',
  KobFinalSnapshot? finalSnapshot,
}) =>
    TournamentCategoryOffer(
      id: kobCategoryId,
      name: 'Open',
      entryFee: 80,
      genderType: genderType,
      bracketFormat: 'king_of_beach',
      teamSize: 1,
      kob: KobCategoryState(
        config: KobConfig(groupCount: 1, groupSize: 4, qualifiers: qualifiers),
        groups: const [
          KobGroupRoster(id: 'A', teamIds: ['a', 'b', 'c', 'd']),
        ],
        finalSnapshot: finalSnapshot,
      ),
    );

Future<List<String>> _pump(
  WidgetTester tester, {
  required TournamentCategoryOffer offer,
  required List<TournamentMatch> matches,
  Set<String> mine = const {},
  double width = 1200,
  Map<String, String> names = _names,
}) async {
  // Altura folgada: a lista é preguiçosa, e o teste lê a tela inteira.
  tester.view.physicalSize = Size(width, 6000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final opened = <String>[];
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: KobPhasesPanel(
          offer: offer,
          categoryCards: [for (final m in matches) kobCard(m, names)],
          athleteTeamIds: mine,
          onOpenMatch: opened.add,
        ),
      ),
    ),
  );
  await tester.pump();
  return opened;
}

/// Todo texto visível, para as checagens de "isto nunca aparece".
Iterable<String> _texts(WidgetTester tester) sync* {
  for (final widget in tester.widgetList<Text>(find.byType(Text))) {
    yield widget.data ?? widget.textSpan?.toPlainText() ?? '';
  }
  for (final widget in tester.widgetList<RichText>(find.byType(RichText))) {
    yield widget.text.toPlainText();
  }
}

void main() {
  testWidgets('antes do sorteio explica que os grupos ainda vêm', (
    tester,
  ) async {
    await _pump(tester, offer: _offer(), matches: const []);

    expect(find.textContaining('assim que o organizador fizer'), findsOne);
  });

  testWidgets('mostra a tabela individual com a atleta em destaque', (
    tester,
  ) async {
    await _pump(
      tester,
      offer: _offer(),
      matches: kobGroupOfFour(lastPending: true),
      mine: {'d'},
    );

    expect(find.text('Grupo A'), findsOneWidget);
    expect(find.textContaining('CLASSIFICATÓRIA · 2 DE 3 JOGOS'), findsOne);
    expect(find.text('VOCÊ'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'Duda \(você\)')), findsOneWidget);
    expect(find.textContaining('cada uma com a parceira'), findsOneWidget);
  });

  testWidgets('diz com quem e contra quem a atleta joga em cada rodada', (
    tester,
  ) async {
    await _pump(
      tester,
      offer: _offer(),
      matches: kobGroupOfFour(lastPending: true),
      mine: {'d'},
    );

    expect(
      find.textContaining('Você joga com Ana contra Bia e Carla'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Você joga com Bia contra Ana e Carla'),
      findsOneWidget,
    );
  });

  testWidgets('avisa a rodada em que a atleta folga', (tester) async {
    final offer = TournamentCategoryOffer(
      id: kobCategoryId,
      name: 'Open',
      entryFee: 80,
      genderType: 'female',
      bracketFormat: 'king_of_beach',
      teamSize: 1,
      kob: const KobCategoryState(
        config: KobConfig(groupCount: 1, groupSize: 5, qualifiers: 0),
      ),
    );

    await _pump(
      tester,
      offer: offer,
      matches: [
        kobMatch(
          id: 'r1',
          sideA: ['a', 'b'],
          sideB: ['c', 'd'],
          sitsOut: ['e'],
        ),
      ],
      mine: {'e'},
    );

    expect(find.textContaining('Você folga nesta rodada'), findsOneWidget);
  });

  testWidgets('tocar num jogo abre a partida', (tester) async {
    final opened = await _pump(
      tester,
      offer: _offer(),
      matches: kobGroupOfFour(lastPending: true),
    );

    await tester.tap(find.text('Ana / Carla'));
    await tester.pump();

    expect(opened, ['A-3']);
  });

  testWidgets('segunda fase ainda não montada mostra as vagas, sem nome vazio',
      (
    tester,
  ) async {
    await _pump(
      tester,
      offer: _offer(qualifiers: 4),
      matches: [
        ...kobGroupOfFour(lastPending: true),
        kobVacancy(
          id: 'v1',
          matchNumber: 10,
          descriptionA: '1º classificado / 4º classificado',
          descriptionB: '2º classificado / 3º classificado',
        ),
      ],
    );

    await tester.tap(find.text('2ª fase'));
    await tester.pumpAndSettle();

    expect(find.textContaining('é montada quando a classificatória'), findsOne);
    expect(find.text('1ª e 4ª classificadas'), findsOneWidget);
    expect(find.text('2ª e 3ª classificadas'), findsOneWidget);
  });

  testWidgets('final mostra cada finalista com a parceira e o pódio', (
    tester,
  ) async {
    await _pump(
      tester,
      offer: _offer(
        finalSnapshot: const KobFinalSnapshot(
          finalists: ['a', 'd'],
          partners: ['c', 'b'],
          third: 'b',
        ),
      ),
      matches: [
        ...kobGroupOfFour(),
        kobMatch(
          id: 'f',
          isFinal: true,
          matchNumber: 4,
          sideA: ['a', 'c'],
          sideB: ['d', 'b'],
          finalistA: 'a',
          finalistB: 'd',
          winner: 'B',
          score: (18, 21),
        ),
      ],
    );

    // Com a final encerrada, o painel já abre nela.
    expect(find.textContaining('Ana com Carla'), findsOneWidget);
    expect(find.textContaining('Duda com Bia'), findsOneWidget);
    expect(find.text('PÓDIO'), findsOneWidget);
    expect(find.textContaining('Rainha da Praia'), findsWidgets);
  });

  testWidgets('cabe num celular de 320 px com nomes longos', (tester) async {
    const longNames = {
      'a': 'Maria Fernanda Albuquerque',
      'b': 'Ana Carolina Vasconcelos',
      'c': 'Gabriela Montenegro Paiva',
      'd': 'Isabela Cristina Figueiredo',
    };

    for (final phase in ['1ª fase', '2ª fase', 'Final']) {
      await _pump(
        tester,
        width: 320,
        names: longNames,
        offer: _offer(qualifiers: 4),
        mine: {'d'},
        matches: [
          ...kobGroupOfFour(),
          kobVacancy(
            id: 'v1',
            matchNumber: 10,
            descriptionA: '1º classificado / 4º classificado',
            descriptionB: '2º classificado / 3º classificado',
          ),
          kobVacancy(
            id: 'f',
            isFinal: true,
            matchNumber: 11,
            descriptionA: '1º da 2ª fase / parceiro',
            descriptionB: '2º da 2ª fase / parceiro',
          ),
        ],
      );
      await tester.tap(find.text(phase));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull, reason: phase);
    }
    // A marca da linha do atleta não é engolida pelo nome longo.
    await tester.tap(find.text('1ª fase'));
    await tester.pumpAndSettle();
    expect(find.text('VOCÊ'), findsOneWidget);
  });

  testWidgets('categoria masculina fala em Rei e parceiro', (tester) async {
    await _pump(
      tester,
      offer: _offer(genderType: 'male'),
      matches: kobGroupOfFour(lastPending: true),
    );

    expect(find.textContaining('cada um com o parceiro'), findsOneWidget);
  });

  testWidgets('o nome de código e os ids nunca aparecem', (tester) async {
    await _pump(
      tester,
      offer: _offer(qualifiers: 4),
      matches: [
        ...kobGroupOfFour(),
        kobVacancy(
          id: 'v1',
          matchNumber: 10,
          descriptionA: '1º classificado / 4º classificado',
          descriptionB: '2º classificado / 3º classificado',
        ),
      ],
    );

    for (final text in _texts(tester)) {
      expect(text.trim(), isNotEmpty);
      expect(text.toLowerCase(), isNot(contains('kob')));
      expect(text.toLowerCase(), isNot(contains('king')));
    }
  });

  group('fases variáveis', () {
    TournamentCategoryOffer offerWith(KobCategoryState state) =>
        TournamentCategoryOffer(
          id: kobCategoryId,
          name: 'Open',
          entryFee: 80,
          genderType: 'female',
          bracketFormat: 'king_of_beach',
          teamSize: 1,
          kob: state,
        );

    testWidgets('fase com dois grupos mostra uma tabela para cada um', (
      tester,
    ) async {
      await _pump(
        tester,
        offer: offerWith(
          KobCategoryState(config: kobConfigOf25, groups: kobFirstGroupsOf25),
        ),
        matches: [
          ...kobStageOf(1, kobFirstGroupsOf25),
          ...kobStageOf(2, kobSecondGroupsOf25, played: false),
          ...kobVacantStageOf(3, ['3']),
        ],
      );

      // Abre na segunda fase, que é a que está valendo.
      expect(find.text('SEGUNDA FASE · 0 DE 10 JOGOS'), findsOneWidget);
      expect(find.text('Passam 4 para a terceira fase.'), findsOneWidget);
      expect(find.text('Grupo A'), findsOneWidget);
      expect(find.text('Grupo B'), findsOneWidget);
      expect(find.text('GRUPO B · RODADA 5'), findsOneWidget);

      await tester.tap(find.text('3ª fase'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'A terceira fase é montada quando a segunda fase termina. '
          'Quem passa joga um novo rodízio, todos contra todos.',
        ),
        findsOneWidget,
      );
      expect(find.text('RODADA 1'), findsOneWidget);
      expect(find.textContaining('As 2 primeiras fazem a final'), findsOne);
      expect(find.text('1ª do Grupo A / 2ª do Grupo B'), findsWidgets);
    });

    testWidgets('fase de vários grupos ainda em vagas já separa os jogos', (
      tester,
    ) async {
      await _pump(
        tester,
        offer: offerWith(
          KobCategoryState(config: kobConfigOf25, groups: kobFirstGroupsOf25),
        ),
        matches: [
          ...kobStageOf(1, kobFirstGroupsOf25),
          ...kobVacantStageOf(2, ['A', 'B']),
        ],
      );
      await tester.tap(find.text('2ª fase'));
      await tester.pumpAndSettle();

      expect(find.textContaining('entra num novo grupo'), findsOneWidget);
      expect(find.text('GRUPO A · RODADA 1'), findsOneWidget);
      expect(find.text('GRUPO B · RODADA 1'), findsOneWidget);
    });

    testWidgets('o máximo de fases cabe num celular de 320 px', (tester) async {
      const config = KobConfig(
        groupCount: 8,
        qualifiers: 32,
        stages: [
          KobStagePlan(groupCount: 8, qualifiers: 16),
          KobStagePlan(groupCount: 4, qualifiers: 8),
          KobStagePlan(groupCount: 2, qualifiers: 4),
          KobStagePlan(groupCount: 1, qualifiers: 2),
        ],
      );
      await _pump(
        tester,
        width: 320,
        offer: offerWith(const KobCategoryState(config: config)),
        matches: [
          ...kobStageOf(1, kobFirstGroupsOf25),
          ...kobVacantStageOf(2, ['A', 'B']),
          ...kobVacantStageOf(3, ['A', 'B']),
          ...kobVacantStageOf(4, ['A', 'B']),
          ...kobVacantStageOf(5, ['5']),
        ],
      );

      for (final (label, title) in [
        ('2ª', 'SEGUNDA FASE'),
        ('3ª', 'TERCEIRA FASE'),
        ('4ª', 'QUARTA FASE'),
        ('5ª', 'QUINTA FASE'),
        ('Final', 'FINAL'),
        ('1ª', 'CLASSIFICATÓRIA'),
      ]) {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: label);
        expect(find.textContaining(title), findsWidgets);
      }
    });
  });
}
