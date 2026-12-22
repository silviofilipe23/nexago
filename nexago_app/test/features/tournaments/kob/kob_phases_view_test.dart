import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/kob/kob_category.dart';
import 'package:nexago_app/features/tournaments/domain/kob/kob_phases_view.dart';

import 'kob_fixtures.dart';

const _twoGroups = [
  KobGroupRoster(id: 'A', teamIds: ['a', 'b', 'c', 'd']),
  KobGroupRoster(id: 'B', teamIds: ['e', 'f', 'g', 'h']),
];

KobCategoryState _state({
  int qualifiers = 4,
  List<KobGroupRoster> groups = const [
    KobGroupRoster(id: 'A', teamIds: ['a', 'b', 'c', 'd']),
  ],
  List<String>? stage2Qualified,
  KobFinalSnapshot? finalSnapshot,
}) {
  return KobCategoryState(
    config: KobConfig(
      groupCount: groups.length,
      groupSize: 4,
      qualifiers: qualifiers,
    ),
    groups: groups,
    stage2Qualified: stage2Qualified,
    finalSnapshot: finalSnapshot,
  );
}

void main() {
  group('classificatória', () {
    test('monta a tabela individual do grupo na ordem de classificação', () {
      final view = buildKobPhasesView(
        state: _state(qualifiers: 0),
        categoryMatches: kobGroupOfFour(),
        myTeamIds: {'d'},
      );

      final table = view.stage1.tables.single;
      expect(table.groupId, 'A');
      expect([for (final row in table.rows) row.teamId], ['a', 'd', 'b', 'c']);
      expect([for (final row in table.rows) row.place], [1, 2, 3, 4]);
      expect(table.rows.first.row.points, 9);
      expect(table.rows.first.row.balance, 20);
      expect(table.complete, isTrue);
      expect(view.stage1.complete, isTrue);
    });

    test('destaca a linha do atleta', () {
      final view = buildKobPhasesView(
        state: _state(qualifiers: 0),
        categoryMatches: kobGroupOfFour(),
        myTeamIds: {'d'},
      );

      final mine = view.stage1.tables.single.rows.where((row) => row.isMine);
      expect(mine.single.teamId, 'd');
    });

    test('sem segunda fase, a linha de corte separa os 2 finalistas', () {
      final view = buildKobPhasesView(
        state: _state(qualifiers: 0),
        categoryMatches: kobGroupOfFour(),
      );

      final table = view.stage1.tables.single;
      expect(view.stage2, isNull);
      expect(table.cutAfter, 2);
      expect(
        [for (final row in table.rows) row.qualifying],
        [true, true, false, false],
      );
    });

    test('grupo sem jogo encerrado mostra a linha, mas ninguém classificado',
        () {
      final pending = [
        kobMatch(id: 'p1', sideA: ['a', 'd'], sideB: ['b', 'c']),
        kobMatch(id: 'p2', round: 2, sideA: ['a', 'b'], sideB: ['c', 'd']),
      ];

      final view = buildKobPhasesView(
        state: _state(qualifiers: 0),
        categoryMatches: pending,
      );

      final table = view.stage1.tables.single;
      expect(table.cutAfter, 2);
      expect(table.rows.any((row) => row.qualifying), isFalse);
      expect(view.stage1.complete, isFalse);
      expect(view.stage1.done, 0);
      expect(view.stage1.total, 2);
    });

    test('com dois grupos, passam por colocação: 1ºs antes dos 2ºs', () {
      final matches = [
        ...kobGroupOfFour(),
        ...kobGroupOfFour(
          groupId: 'B',
          ids: ['e', 'f', 'g', 'h'],
          firstMatchNumber: 4,
        ),
      ];

      final view = buildKobPhasesView(
        state: _state(groups: _twoGroups),
        categoryMatches: matches,
      );

      expect([for (final t in view.stage1.tables) t.groupId], ['A', 'B']);
      for (final table in view.stage1.tables) {
        expect(table.cutAfter, 2);
      }
      expect(
        [for (final row in view.stage1.tables.last.rows) row.qualifying],
        [true, true, false, false],
      );
    });

    test('sem os grupos no torneio, lê os grupos dos próprios jogos', () {
      final view = buildKobPhasesView(
        state: _state(qualifiers: 0, groups: const []),
        categoryMatches: kobGroupOfFour(),
      );

      final ids = {
        for (final row in view.stage1.tables.single.rows) row.teamId
      };
      expect(ids, {'a', 'b', 'c', 'd'});
    });

    test('W.O. sem placar vale a vitória e nenhum ponto de jogo', () {
      final view = buildKobPhasesView(
        state: _state(qualifiers: 0),
        categoryMatches: [
          kobMatch(id: 'wo', sideA: ['a', 'd'], sideB: ['b', 'c'], winner: 'A'),
        ],
      );

      final winner = view.stage1.tables.single.rows.firstWhere(
        (row) => row.teamId == 'a',
      );
      expect(winner.row.wins, 1);
      expect(winner.row.points, 3);
      expect(winner.row.scored, 0);
    });

    test('quem o organizador confirmou no empate fica acima da linha', () {
      // Empate total entre os quatro: nenhum jogo terminou com vencedor…
      // …então o empate é forçado com dois jogos espelhados.
      final matches = [
        kobMatch(
          id: 't1',
          sideA: ['a', 'b'],
          sideB: ['c', 'd'],
          winner: 'A',
          score: (21, 19),
        ),
        kobMatch(
          id: 't2',
          round: 2,
          matchNumber: 2,
          sideA: ['c', 'd'],
          sideB: ['a', 'b'],
          winner: 'A',
          score: (21, 19),
        ),
      ];
      final finalMatch = kobMatch(
        id: 'f',
        isFinal: true,
        matchNumber: 3,
        sideA: ['c', 'a'],
        sideB: ['d', 'b'],
        finalistA: 'c',
        finalistB: 'd',
      );

      final view = buildKobPhasesView(
        state: _state(qualifiers: 0),
        categoryMatches: [...matches, finalMatch],
      );

      final table = view.stage1.tables.single;
      expect([for (final row in table.rows) row.teamId], ['c', 'd', 'a', 'b']);
      expect(table.cutAfter, 2);
    });
  });

  group('rodadas', () {
    test('agrupa os jogos por rodada com quem folga', () {
      final matches = [
        kobMatch(
          id: 'r1',
          round: 1,
          sideA: ['a', 'b'],
          sideB: ['c', 'd'],
          sitsOut: ['e'],
        ),
        kobMatch(
          id: 'r2',
          round: 2,
          matchNumber: 2,
          sideA: ['a', 'e'],
          sideB: ['b', 'c'],
          sitsOut: ['d'],
        ),
      ];

      final view = buildKobPhasesView(
        state: _state(
          qualifiers: 0,
          groups: const [
            KobGroupRoster(id: 'A', teamIds: ['a', 'b', 'c', 'd', 'e']),
          ],
        ),
        categoryMatches: matches,
        myTeamIds: {'e'},
      );

      final rounds = view.stage1.rounds;
      expect([for (final r in rounds) r.round], [1, 2]);
      expect(rounds.first.sitsOut, ['e']);
      expect(rounds.first.mySitsOut, isTrue);
      expect(rounds.last.mySitsOut, isFalse);
    });
  });

  group('segunda fase', () {
    test('antes de montada são só vagas: sem tabela, com os jogos', () {
      final view = buildKobPhasesView(
        state: _state(),
        categoryMatches: [
          ...kobGroupOfFour(lastPending: true),
          kobVacancy(
            id: 'v1',
            matchNumber: 10,
            descriptionA: '1º classificado / 4º classificado',
            descriptionB: '2º classificado / 3º classificado',
          ),
        ],
      );

      expect(view.stage2, isNotNull);
      expect(view.stage2!.built, isFalse);
      expect(view.stage2!.tables, isEmpty);
      expect(view.stage2!.rounds.single.matches.single.id, 'v1');
      expect(view.current, KobPhaseKey.stage1);
    });

    test('montada, vira um grupo único com tabela própria', () {
      final stage2 = kobGroupOfFour(
        groupId: '2',
        ids: ['a', 'd', 'b', 'c'],
        firstMatchNumber: 10,
        lastPending: true,
      ).map((m) => kobMatch(
            id: 's2-${m.id}',
            stage: 2,
            groupId: '2',
            round: m.round,
            matchNumber: m.matchNumber,
            sideA: m.kob!.sideA,
            sideB: m.kob!.sideB,
            winner: m.winnerSide,
            score: m.sets.isEmpty ? null : (m.sets.first.a, m.sets.first.b),
          ));

      final view = buildKobPhasesView(
        state: _state(stage2Qualified: ['a', 'd', 'b', 'c']),
        categoryMatches: [...kobGroupOfFour(), ...stage2],
      );

      expect(view.current, KobPhaseKey.stage2);
      expect(view.stage2!.built, isTrue);
      expect(view.stage2!.tables.single.groupId, kobSecondStageGroupId);
      expect(view.stage2!.tables.single.rows, hasLength(4));
      // Quem passou fica marcado na classificatória pelo elenco confirmado.
      expect(
        view.stage1.tables.single.rows.every((row) => row.qualifying),
        isTrue,
      );
    });
  });

  group('final e pódio', () {
    final finalMatch = kobMatch(
      id: 'f',
      isFinal: true,
      matchNumber: 4,
      sideA: ['a', 'c'],
      sideB: ['d', 'b'],
      finalistA: 'a',
      finalistB: 'd',
      winner: 'B',
      score: (18, 21),
    );

    test('cada finalista aparece com o parceiro que escolheu', () {
      final view = buildKobPhasesView(
        state: _state(qualifiers: 0),
        categoryMatches: [...kobGroupOfFour(), finalMatch],
      );

      expect(view.current, KobPhaseKey.finalMatch);
      expect(view.finalView!.finalists, ['a', 'd']);
      expect(view.finalView!.partners, ['c', 'b']);
    });

    test('o título é da finalista do lado vencedor, não do parceiro', () {
      final view = buildKobPhasesView(
        state: _state(
          qualifiers: 0,
          finalSnapshot: const KobFinalSnapshot(
            finalists: ['a', 'd'],
            partners: ['c', 'b'],
            third: 'b',
          ),
        ),
        categoryMatches: [...kobGroupOfFour(), finalMatch],
      );

      expect(view.podium!.champion, 'd');
      expect(view.podium!.championPartner, 'b');
      expect(view.podium!.runnerUp, 'a');
      expect(view.podium!.third, 'b');
    });

    test('sem o retrato da final, o 3º é o melhor que não é finalista', () {
      final view = buildKobPhasesView(
        state: _state(qualifiers: 0),
        categoryMatches: [...kobGroupOfFour(), finalMatch],
      );

      // Tabela do grupo: a, d, b, c. Finalistas a e d; o 3º é b.
      expect(view.podium!.third, 'b');
    });

    test('sem vencedor não há pódio', () {
      final pending = kobMatch(
        id: 'f',
        isFinal: true,
        sideA: ['a', 'c'],
        sideB: ['d', 'b'],
        finalistA: 'a',
        finalistB: 'd',
      );

      expect(kobPodiumOf([pending]), isNull);
    });

    test('final ainda vaga não tem finalistas', () {
      final view = buildKobPhasesView(
        state: _state(qualifiers: 0),
        categoryMatches: [
          ...kobGroupOfFour(lastPending: true),
          kobVacancy(
            id: 'f',
            isFinal: true,
            matchNumber: 4,
            descriptionA: '1º classificado / parceiro',
            descriptionB: '2º classificado / parceiro',
          ),
        ],
      );

      expect(view.finalView, isNotNull);
      expect(view.finalView!.built, isFalse);
      expect(view.podium, isNull);
      expect(view.current, KobPhaseKey.stage1);
    });
  });

  test('categoria sem jogos não tem o que mostrar', () {
    final view = buildKobPhasesView(
      state: _state(),
      categoryMatches: const [],
    );

    expect(view.hasMatches, isFalse);
  });
}
