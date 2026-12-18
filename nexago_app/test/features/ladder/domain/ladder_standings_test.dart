import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/ladder/domain/ladder_score_draft.dart';
import 'package:nexago_app/features/ladder/domain/ladder_standings.dart';

import '../support/ladder_fixtures.dart';

void main() {
  group('standingsPreview', () {
    test('vitórias, depois saldo de games', () {
      final g = testGroup(resultStatus: 'reported', sets: playedSets);
      final p = standingsPreview(g, padelProfile);
      expect(p.source, LadderStandingSource.computed);
      expect(p.rows.map((r) => r.uid), ['u1', 'u2', 'u4', 'u3']);
      expect(p.rows.map((r) => r.wins), [3, 1, 1, 1]);
      expect(p.rows.map((r) => r.balance), [9, 1, -3, -7]);
      expect(p.rows.map((r) => r.delta), [-2, -1, 1, 2]);
      expect(p.unresolvedTies, isEmpty);
    });

    test('empate sem desempate: vale a posição de início e o aviso', () {
      // Três 6×4 com o mesmo saldo: u1+u4, u1+u2 vencem; u2+u4 vence o 3º.
      final g = testGroup(resultStatus: 'reported', sets: [
        [set(6, 4)],
        [set(6, 4)],
        [set(4, 6)],
      ]);
      final p = standingsPreview(g, padelProfile);
      expect(p.rows.map((r) => r.uid), ['u1', 'u2', 'u4', 'u3']);
      expect(p.unresolvedTies, [
        ['u1', 'u2', 'u4'],
      ]);
      expect(myTieCluster(g, padelProfile, 'u4'), ['u1', 'u2', 'u4']);
      expect(myTieCluster(g, padelProfile, 'u3'), isNull);
    });

    test('desempate registrado decide entre os empatados', () {
      final g = testGroup(
        resultStatus: 'reported',
        sets: [
          [set(6, 4)],
          [set(6, 4)],
          [set(4, 6)],
        ],
        tiebreak: ['u4', 'u2', 'u1'],
      );
      final p = standingsPreview(g, padelProfile);
      expect(p.rows.map((r) => r.uid), ['u4', 'u2', 'u1', 'u3']);
      expect(p.unresolvedTies, isEmpty);
    });

    test('ordem manual do organizador vence o cálculo', () {
      final g = testGroup(
        resultStatus: 'confirmed',
        sets: playedSets,
        manualOrder: ['u3', 'u1', 'u2', 'u4'],
      );
      final p = standingsPreview(g, padelProfile);
      expect(p.source, LadderStandingSource.manual);
      expect(p.rows.map((r) => r.uid), ['u3', 'u1', 'u2', 'u4']);
      expect(myTieCluster(g, padelProfile, 'u1'), isNull);
    });

    test('W.O.: quem levou desce 2, os outros ficam', () {
      final g = testGroup(walkovers: [
        {'uid': 'u4', 'reason': 'no_proposal'},
      ]);
      final p = standingsPreview(g, padelProfile);
      expect(p.source, LadderStandingSource.walkover);
      expect(p.rows.map((r) => r.delta), [0, 0, 0, 2]);
      expect(p.rows.last.walkover, isTrue);
    });

    test('sem placar: não jogado, ninguém se mexe', () {
      final p = standingsPreview(testGroup(), padelProfile);
      expect(p.source, LadderStandingSource.notPlayed);
      expect(p.rows.every((r) => r.delta == 0), isTrue);
    });

    test('fechado: lê a classificação gravada', () {
      final g = testGroup(status: 'closed', standings: [
        {'uid': 'u2', 'place': 1, 'delta': -2},
        {'uid': 'u1', 'place': 2, 'delta': -1},
        {'uid': 'u4', 'place': 3, 'delta': 1},
        {'uid': 'u3', 'place': 4, 'delta': 2},
      ]);
      final p = standingsPreview(g, padelProfile);
      expect(p.source, LadderStandingSource.finalResult);
      expect(p.rows.map((r) => r.uid), ['u2', 'u1', 'u4', 'u3']);
    });

    test('interrompido: mais games vence; empate não dá vitória', () {
      final g = testGroup(
        resultStatus: 'reported',
        sets: [
          [set(3, 3)],
          [set(4, 2)],
          [set(6, 2)],
        ],
        interrupted: [true, true, false],
      );
      final tally = tallyGroup(g, padelProfile);
      expect(tally['u1']!.wins, 2);
      expect(tally['u4']!.wins, 0);
      expect(tally['u4']!.balance, 0 - 2 - 4);
    });
  });

  group('parseGameDraft (mesma validação do servidor)', () {
    test('6×4 vale', () {
      final r =
          parseGameDraft(const LadderGameDraft(a: '6', b: '4'), padelProfile);
      expect(r.error, isNull);
      expect(r.sets.single.a, 6);
    });

    test('6×5 não fecha o set', () {
      final r =
          parseGameDraft(const LadderGameDraft(a: '6', b: '5'), padelProfile);
      expect(r.error, isNotNull);
      expect(r.error, isNot(startsWith('Set 1')));
    });

    test('7×6 pede o tie-break', () {
      const draft = LadderGameDraft(a: '7', b: '6');
      expect(draftKind(draft, padelProfile).wire, 'games_tiebreak');
      expect(parseGameDraft(draft, padelProfile).error,
          'Informe os pontos do tie-break.');
      final ok =
          parseGameDraft(draft.copyWith(tbA: '7', tbB: '4'), padelProfile);
      expect(ok.error, isNull);
      expect(ok.sets.single.tb?.a, 7);
    });

    test('interrompido aceita o parcial (3×3) e recusa o fora do intervalo',
        () {
      const draft = LadderGameDraft(a: '3', b: '3', interrupted: true);
      expect(parseGameDraft(draft, padelProfile).error, isNull);
      expect(
        parseGameDraft(draft.copyWith(a: '9'), padelProfile).error,
        'Placar parcial fora do intervalo.',
      );
    });

    test('campo vazio pede os games', () {
      expect(
        parseGameDraft(const LadderGameDraft(a: '6'), padelProfile).error,
        'Informe os games das duas duplas.',
      );
    });

    test('resultPayload monta os 3 jogos ou aponta o jogo com erro', () {
      final ok = resultPayload(const [
        LadderGameDraft(a: '6', b: '3'),
        LadderGameDraft(a: '6', b: '1'),
        LadderGameDraft(a: '7', b: '6', tbA: '7', tbB: '4'),
      ], padelProfile);
      expect(ok.error, isNull);
      expect(ok.games[2], {
        'sets': [
          {
            'a': 7,
            'b': 6,
            'tb': {'a': 7, 'b': 4},
          },
        ],
        'interrupted': false,
      });
      final bad = resultPayload(const [
        LadderGameDraft(a: '6', b: '3'),
        LadderGameDraft(a: '6', b: '5'),
        LadderGameDraft(a: '6', b: '0'),
      ], padelProfile);
      expect(bad.error, startsWith('Jogo 2: '));
    });

    test('gameScoreText', () {
      final g = testGroup(sets: playedSets, interrupted: [true, false, false]);
      expect(gameScoreText(g.games[0]), '6×3 · interrompido');
      expect(gameScoreText(g.games[2]), '7×6 (7-4)');
      expect(gameScoreText(testGroup().games[0]), '—');
    });
  });
}
