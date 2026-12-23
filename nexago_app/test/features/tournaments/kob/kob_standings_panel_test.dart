import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/kob/kob_category.dart';
import 'package:nexago_app/features/tournaments/domain/kob/kob_phases_view.dart';
import 'package:nexago_app/features/tournaments/domain/kob/kob_round_scores.dart';
import 'package:nexago_app/features/tournaments/domain/kob/kob_words.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/kob/kob_standings_panel.dart';

import 'kob_fixtures.dart';
import 'kob_stage_fixtures.dart';

const _oneGroup = KobConfig(groupCount: 1, groupSize: 4, qualifiers: 0);
const _names = {'a': 'Ana', 'b': 'Bia', 'c': 'Carla', 'd': 'Duda'};
const _words = KobWords.female;

KobPhasesView _viewOf(
  List<TournamentMatch> matches, {
  KobConfig config = _oneGroup,
  List<KobGroupRoster> groups = const [],
}) =>
    buildKobPhasesView(
      state: KobCategoryState(config: config, groups: groups),
      categoryMatches: matches,
      myTeamIds: const {},
    );

List<String> _labels(KobStageView stage, String id) =>
    [for (final s in kobRoundScoresOf(stage, 'A', id)) s.label];

Future<void> _pump(
  WidgetTester tester, {
  required List<TournamentMatch> matches,
  KobConfig config = _oneGroup,
  List<KobGroupRoster> groups = const [],
  Map<String, String> names = _names,
  Set<String> mine = const {},
  double width = 1200,
}) async {
  tester.view.physicalSize = Size(width, 9000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: KobStandingsPanel(
          offer: TournamentCategoryOffer(
            id: kobCategoryId,
            name: 'Open',
            entryFee: 80,
            genderType: 'female',
            bracketFormat: 'king_of_beach',
            teamSize: 1,
            kob: KobCategoryState(config: config, groups: groups),
          ),
          categoryCards: [for (final m in matches) kobCard(m, names)],
          athleteTeamIds: mine,
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  group('pontuação por rodada', () {
    test('os pontos são os do lado do atleta, com vitória e derrota', () {
      final stage = _viewOf(kobGroupOfFour(lastPending: true)).stages.first;

      expect(_labels(stage, 'a'), ['21', '21', '–']);
      expect(_labels(stage, 'd'), ['21', '15', '–']);
      expect(
        [for (final s in kobRoundScoresOf(stage, 'A', 'd')) s.state],
        [
          KobRoundScoreState.won,
          KobRoundScoreState.lost,
          KobRoundScoreState.pending,
        ],
      );
    });

    test('mostra a folga num grupo de 5', () {
      final roster = kobRoster('A', [1, 2, 3, 4, 5]);
      final stage = _viewOf(
        kobStageOf(1, [roster]),
        config: const KobConfig(groupCount: 1, groupSize: 5, qualifiers: 0),
        groups: [roster],
      ).stages.first;

      for (final id in roster.teamIds) {
        expect(_labels(stage, id).where((l) => l == 'Folga'), hasLength(1));
      }
    });

    test('W.O. sem sets não vira 0', () {
      final stage = _viewOf([
        kobMatch(
          id: 'wo',
          sideA: const ['a', 'd'],
          sideB: const ['b', 'c'],
          winner: 'A',
        ),
      ]).stages.first;

      expect(_labels(stage, 'a'), ['W.O.']);
      expect(
        kobRoundScoresOf(stage, 'A', 'b').single.description,
        'Rodada 1: derrota por W.O.',
      );
    });

    test('jogo ao vivo mostra o placar sem entrar na tabela', () {
      final stage = _viewOf([
        kobMatch(
          id: 'live',
          sideA: const ['a', 'd'],
          sideB: const ['b', 'c'],
          score: (7, 5),
          status: TournamentMatchStatus.inProgress,
        ),
      ]).stages.first;
      final score = kobRoundScoresOf(stage, 'A', 'b').single;

      expect((score.state, score.label), (KobRoundScoreState.live, '5'));
      expect(kobStageHasLiveMatch(stage), isTrue);
      expect(stage.tables.single.rows.every((r) => r.row.played == 0), isTrue);
    });
  });

  group('geral da fase', () {
    test('junta os grupos na ordem da vaga', () {
      final stage = _viewOf(
        kobStageOf(1, kobFirstGroupsOf25),
        config: kobConfigOf25,
        groups: kobFirstGroupsOf25,
      ).stages.first;
      final rows = kobOverallRows(stage, _words);

      expect(rows, hasLength(25));
      expect([for (final r in rows) r.place], List.generate(25, (i) => i + 1));
      expect(
        rows.take(5).every((r) => r.groupPlace.startsWith('1ª do Grupo')),
        isTrue,
      );
      // Quem passa fica todo acima da linha.
      expect(rows.take(10).every((r) => r.qualifying), isTrue);
      expect(rows.skip(10).any((r) => r.qualifying), isFalse);
    });

    test('some com um grupo só e antes do primeiro resultado', () {
      final single = _viewOf(kobGroupOfFour()).stages.first;
      final undecided = _viewOf(
        kobStageOf(1, kobFirstGroupsOf25, played: false),
        config: kobConfigOf25,
        groups: kobFirstGroupsOf25,
      ).stages.first;

      expect(kobOverallRows(single, _words), isEmpty);
      expect(kobOverallRows(undecided, _words), isEmpty);
    });
  });

  test('a final só conta como montada quando tem elenco', () {
    final vacancy = kobVacancy(
      id: 'f',
      descriptionA: '1º classificado',
      descriptionB: '2º classificado',
      isFinal: true,
    );
    final set = kobMatch(
      id: 'f',
      sideA: const ['a', 'c'],
      sideB: const ['b', 'd'],
      isFinal: true,
      finalistA: 'a',
      finalistB: 'b',
    );

    expect(kobFinalHasLineup([...kobGroupOfFour(), vacancy]), isFalse);
    expect(kobFinalHasLineup([...kobGroupOfFour(), set]), isTrue);
  });

  testWidgets('mostra só a pontuação, sem os jogos', (tester) async {
    await _pump(tester, matches: kobGroupOfFour(), mine: {'d'});

    expect(find.text('Grupo A'), findsOneWidget);
    expect(find.text('VOCÊ'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('Rodada 1: vitória, 21 pontos')),
      findsWidgets,
    );
    expect(find.textContaining('RODADA'), findsNothing);
  });

  testWidgets('abre na última fase montada e troca pelo seletor', (
    tester,
  ) async {
    await _pump(
      tester,
      matches: [
        ...kobStageOf(1, kobFirstGroupsOf25),
        ...kobStageOf(2, kobSecondGroupsOf25, played: false),
        ...kobVacantStageOf(3, ['3']),
      ],
      config: kobConfigOf25,
      groups: kobFirstGroupsOf25,
      names: const {},
    );
    expect(find.textContaining('SEGUNDA FASE ·'), findsOneWidget);

    await tester.tap(find.text('1ª fase'));
    await tester.pumpAndSettle();
    expect(find.text('Quem passou de fase'), findsOneWidget);

    await tester.tap(find.text('3ª fase'));
    await tester.pumpAndSettle();
    expect(find.textContaining('é montada quando'), findsOneWidget);
  });

  testWidgets('cabe num celular de 320 com letra grande', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pump(
      tester,
      matches: kobStageOf(1, kobFirstGroupsOf25),
      config: kobConfigOf25,
      groups: kobFirstGroupsOf25,
      names: const {'s1': 'Maria Aparecida dos Santos Albuquerque'},
      mine: {'s1'},
      width: 320,
    );

    expect(tester.takeException(), isNull);
  });
}
