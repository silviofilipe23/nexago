import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/kob/kob_category.dart';
import 'package:nexago_app/features/tournaments/domain/kob/kob_labels.dart';
import 'package:nexago_app/features/tournaments/domain/kob/kob_match_info.dart';
import 'package:nexago_app/features/tournaments/domain/kob/kob_phases_view.dart';
import 'package:nexago_app/features/tournaments/domain/kob/kob_words.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_display.dart';

import 'kob_fixtures.dart';
import 'kob_stage_fixtures.dart';

KobPhasesView _viewOf25(
  List<TournamentMatch> matches, {
  Map<int, KobStageSnapshot> builtStages = const {},
}) =>
    buildKobPhasesView(
      state: KobCategoryState(
        config: kobConfigOf25,
        groups: kobFirstGroupsOf25,
        builtStages: builtStages,
      ),
      categoryMatches: matches,
      myTeamIds: {'s3'},
    );

Set<String> _qualifying(KobStageView stage) => {
      for (final table in stage.tables)
        for (final row in table.rows)
          if (row.qualifying) row.teamId,
    };

List<String> _order(KobTableView table) =>
    [for (final row in table.rows) row.teamId];

TournamentMatch _finalOf(
  String finalistA,
  String finalistB, {
  String? winner,
}) =>
    kobMatch(
      id: 'final',
      isFinal: true,
      matchNumber: 999,
      sideA: [finalistA, 's90'],
      sideB: [finalistB, 's91'],
      finalistA: finalistA,
      finalistB: finalistB,
      winner: winner,
      score: winner == null ? null : (21, 18),
    );

void main() {
  group('torneio de 25 atletas', () {
    final first = kobStageOf(1, kobFirstGroupsOf25);
    final second = kobStageOf(2, kobSecondGroupsOf25);
    final third = kobStageOf(3, [kobThirdGroupOf25]);

    test('antes das fases seguintes, só a classificatória tem tabelas', () {
      final view = _viewOf25([
        ...first,
        ...kobVacantStageOf(2, ['A', 'B']),
        ...kobVacantStageOf(3, ['3']),
      ]);

      expect([for (final stage in view.stages) stage.stage], [1, 2, 3]);
      expect([for (final stage in view.stages) stage.tables.length], [5, 0, 0]);
      expect(view.current, const KobPhaseKey.stage(1));
      expect(_qualifying(view.stages.first), {
        for (var n = 1; n <= 10; n++) 's$n',
      });
      expect(
        [for (final table in view.stages.first.tables) table.cutAfter],
        [2, 2, 2, 2, 2],
      );
      // Mesmo em vagas, os jogos da segunda fase já se dividem em dois grupos.
      expect(view.stages[1].hasManyGroups, isTrue);
      expect(view.stages[2].hasManyGroups, isFalse);
    });

    test('a segunda fase tem uma tabela por grupo, cada uma com o seu corte',
        () {
      final view = _viewOf25([
        ...first,
        ...second,
        ...kobVacantStageOf(3, ['3']),
      ]);

      final stage = view.stages[1];
      expect(view.current, const KobPhaseKey.stage(2));
      expect([for (final table in stage.tables) table.groupId], ['A', 'B']);
      expect([for (final table in stage.tables) table.cutAfter], [2, 2]);
      expect(_qualifying(stage), {'s1', 's2', 's3', 's4'});
      expect(stage.total, 10);
      expect(stage.complete, isTrue);
    });

    test('a mesma letra em duas fases não mistura as tabelas nem os jogos', () {
      final view = _viewOf25([...second, ...first]);

      final firstA = view.stages[0].tables.first;
      final secondA = view.stages[1].tables.first;
      expect(firstA.groupId, secondA.groupId);
      expect(_order(firstA).toSet(), {'s1', 's10', 's11', 's20', 's21'});
      expect(_order(secondA).toSet(), {'s1', 's3', 's5', 's7', 's9'});
      // Cada um fez os 4 jogos do rodízio de 5 naquela fase, não 8.
      for (final row in [...firstA.rows, ...secondA.rows]) {
        expect(row.row.played, 4);
      }
      for (final stage in view.stages.take(2)) {
        for (final round in stage.rounds) {
          expect(round.matches, hasLength(1));
          expect(round.matches.single.kob!.stage, stage.stage);
        }
      }
    });

    test('a terceira fase é um grupo só e leva dois à final', () {
      final view = _viewOf25([...first, ...second, ...third]);

      expect(view.current, const KobPhaseKey.stage(3));
      expect(_order(view.stages[2].tables.single), ['s1', 's2', 's3', 's4']);
      expect(view.stages[2].tables.single.cutAfter, 2);
    });

    test('final encerrada: campeão, vice e o 3º da última fase', () {
      final view = _viewOf25([
        ...first,
        ...second,
        ...third,
        _finalOf('s1', 's2', winner: 'B'),
      ]);

      expect(view.current, KobPhaseKey.finalMatch);
      expect(view.podium!.champion, 's2');
      expect(view.podium!.runnerUp, 's1');
      expect(view.podium!.third, 's3');
    });

    test('quem passou é quem está na fase seguinte, não a projeção', () {
      // O organizador resolveu diferente da tabela: s11 entrou no lugar de s10.
      final confirmed = [
        kobSecondGroupsOf25.first,
        kobRoster('B', [2, 4, 6, 8, 11]),
      ];
      final view = _viewOf25([
        ...first,
        ...kobStageOf(2, confirmed, played: false),
      ]);

      expect(_qualifying(view.stages.first), contains('s11'));
      expect(_qualifying(view.stages.first), isNot(contains('s10')));
    });

    test('a semeadura de cada grupo vem do retrato, por letra', () {
      final seeded = [
        kobRoster('A', [9, 7, 5, 3, 1]),
        kobRoster('B', [10, 8, 6, 4, 2]),
      ];
      final view = _viewOf25(
        [...first, ...kobStageOf(2, kobSecondGroupsOf25, played: false)],
        builtStages: {2: kobSnapshotOf(seeded)},
      );

      // Sem jogo encerrado, todos empatam e vale a ordem de entrada.
      expect(_order(view.stages[1].tables.first), seeded.first.teamIds);
      expect(_order(view.stages[1].tables.last), seeded.last.teamIds);
    });
  });

  group('última fase com vários grupos', () {
    const config = KobConfig(
      groupCount: 4,
      qualifiers: 8,
      stages: [KobStagePlan(groupCount: 2, qualifiers: 2)],
    );
    final semifinals = [
      kobRoster('A', [1, 6, 7, 8]),
      kobRoster('B', [2, 3, 4, 5]),
    ];

    KobPhasesView viewOf(List<TournamentMatch> matches) => buildKobPhasesView(
          state: const KobCategoryState(config: config),
          categoryMatches: matches,
        );

    test('sai um finalista de cada grupo', () {
      final stage = viewOf(kobStageOf(2, semifinals)).stages.last;

      expect([for (final table in stage.tables) table.cutAfter], [1, 1]);
      expect(_qualifying(stage), {'s1', 's2'});
    });

    test('o 3º é o melhor entre TODOS os grupos que não é finalista', () {
      // A ordem dos grupos não decide: o melhor 2º é o mesmo com eles trocados.
      final swapped = [
        KobGroupRoster(id: 'A', teamIds: semifinals.last.teamIds),
        KobGroupRoster(id: 'B', teamIds: semifinals.first.teamIds),
      ];
      final thirds = [
        for (final groups in [semifinals, swapped])
          viewOf([
            ...kobStageOf(2, groups),
            _finalOf('s1', 's2', winner: 'A'),
          ]).podium!.third,
      ];

      expect(thirds, ['s3', 's3']);
    });

    test('o 3º gravado pelo servidor vence o derivado', () {
      final view = buildKobPhasesView(
        state: const KobCategoryState(
          config: config,
          finalSnapshot: KobFinalSnapshot(
            finalists: ['s1', 's2'],
            partners: ['s90', 's91'],
            third: 's5',
          ),
        ),
        categoryMatches: [
          ...kobStageOf(2, semifinals),
          _finalOf('s1', 's2', winner: 'A'),
        ],
      );

      expect(view.podium!.third, 's5');
    });
  });

  group('plano e retratos gravados', () {
    test('lê as fases do plano e os retratos de cada uma', () {
      final state = KobCategoryState.fromRaw(
        categoryRaw: null,
        opsRaw: {
          'bracketConfig': {
            'groupCount': 5,
            'groupSize': 5,
            'qualifiers': 10,
            'firstScoring': {'bestOf': 1, 'setTarget': 15},
            'stages': [
              {
                'groupCount': 2,
                'qualifiers': 4,
                'scoring': {'bestOf': 1, 'setTarget': 15},
              },
              {'groupCount': 1, 'qualifiers': 2},
            ],
          },
          'kobStage2': {
            'qualified': ['a', 'b', 'c'],
            'groups': [
              {
                'id': 'A',
                'teamIds': ['a', 'c'],
              },
              {
                'id': 'B',
                'teamIds': ['b'],
              },
            ],
          },
          'kobStage3': {
            'qualified': ['a', 'b'],
            'groups': [
              {
                'id': '3',
                'teamIds': ['a', 'b'],
              },
            ],
          },
        },
      );

      expect(state.config.decisiveStage, 3);
      expect(state.config.decisiveGroupCount, 1);
      expect([
        for (var n = 1; n <= 3; n++) state.config.qualifiersOf(n)
      ], [
        10,
        4,
        2,
      ]);
      expect(state.builtStages.keys, [2, 3]);
      expect(state.builtStages[2]!.groups.last.teamIds, ['b']);
      expect(state.builtStages[3]!.groups.single.id, '3');
    });

    test('retrato antigo, sem grupos, é um grupo com o número da fase', () {
      final state = KobCategoryState.fromRaw(
        categoryRaw: null,
        opsRaw: {
          'bracketConfig': {'groupCount': 1, 'qualifiers': 4},
          'kobStage2': {
            'qualified': ['d', 'a', 'c', 'b'],
          },
        },
      );

      expect(state.builtStages[2]!.groups.single.id, '2');
      final view = buildKobPhasesView(
        state: state,
        categoryMatches: [
          ...kobGroupOfFour(),
          kobMatch(
            id: 's2',
            stage: 2,
            groupId: '2',
            matchNumber: 10,
            sideA: ['a', 'd'],
            sideB: ['b', 'c'],
          ),
        ],
      );
      expect(_order(view.stages.last.tables.single), ['d', 'a', 'c', 'b']);
    });

    test('sem `stages`, o plano é uma segunda fase de um grupo só', () {
      for (final stages in [null, const <dynamic>[]]) {
        final config = KobConfig.fromRaw({
          'groupCount': 2,
          'qualifiers': 4,
          'stages': stages,
        })!;
        expect(config.laterStages.single.groupCount, 1);
        expect(config.qualifiersOf(1), 4);
        expect(config.qualifiersOf(2), 2);
      }
    });

    test('com 0 classificados, da classificatória direto para a final', () {
      const config = KobConfig(groupCount: 1, qualifiers: 0);

      expect(config.laterStages, isEmpty);
      expect(config.decisiveStage, 1);
      expect(config.qualifiersOf(1), 2);
    });
  });

  group('rótulos', () {
    String labelOf(int stage, String groupId) => matchRoundLabel(
          kobMatch(
            id: 'm',
            stage: stage,
            groupId: groupId,
            sideA: ['a', 'b'],
            sideB: ['c', 'd'],
          ),
        );

    test('fase seguinte com vários grupos diz o grupo; com um só, não', () {
      expect(labelOf(2, 'A'), 'Segunda fase · Grupo A · Rodada 1');
      expect(labelOf(2, '2'), 'Segunda fase · Rodada 1');
      expect(labelOf(3, '3'), 'Terceira fase · Rodada 1');
      expect(labelOf(3, 'B'), 'Terceira fase · Grupo B · Rodada 1');
    });

    test('todas as fases têm nome', () {
      expect([
        for (var n = 1; n <= kobMaxGroupStages; n++) kobStageName(n)
      ], [
        'Classificatória',
        'Segunda fase',
        'Terceira fase',
        'Quarta fase',
        'Quinta fase',
      ]);
    });

    test('a partida guarda a fase além da segunda', () {
      final info = KobMatchInfo.fromMatchData('kob_round', {
        'kobStage': 4,
        'kobGroupId': 'B',
      });

      expect(info!.stage, 4);
      expect(kobRoundLabel(info, 2), 'Quarta fase · Grupo B · Rodada 2');
    });

    test('vagas novas concordam com a categoria feminina', () {
      const words = KobWords.female;
      expect(words.slotText('1º do Grupo A'), '1ª do Grupo A');
      expect(words.slotText('2º melhor 3º'), '2ª melhor 3ª');
      expect(words.slotText('1º melhor 1º'), '1ª melhor 1ª');
      expect(words.slotText('1º da 3ª fase'), '1ª da 3ª fase');
      expect(
        words.sideText('1º do Grupo A / 2º melhor 3º'),
        '1ª do Grupo A / 2ª melhor 3ª',
      );
      expect(
        words.sideText('2º da 3ª fase / parceiro'),
        '2ª da 3ª fase e parceira',
      );
    });

    test('na masculina ficam como o servidor gravou', () {
      const words = KobWords.male;
      expect(words.slotText('2º melhor 3º'), '2º melhor 3º');
      expect(
        words.sideText('1º do Grupo A / 2º do Grupo B'),
        '1º do Grupo A / 2º do Grupo B',
      );
    });

    test('quem faz a final depende dos grupos da última fase', () {
      expect(
        KobWords.female.finalistsSentence(decisiveGroups: 1),
        'As 2 primeiras fazem a final',
      );
      expect(
        KobWords.female.finalistsSentence(decisiveGroups: 2),
        'As primeiras colocadas dos dois grupos fazem a final',
      );
      expect(
        KobWords.male.finalistsSentence(decisiveGroups: 3),
        'Os dois melhores entre os primeiros colocados dos grupos fazem a final',
      );
    });
  });
}
