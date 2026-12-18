import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/ladder/domain/ladder.dart';
import 'package:nexago_app/features/ladder/domain/ladder_labels.dart';
import 'package:nexago_app/features/ladder/domain/ladder_ranking.dart';

import '../support/ladder_fixtures.dart';

void main() {
  group('Ladder.fromMap', () {
    test('lê divisões, rodada e o perfil de placar', () {
      final ladder = testLadder();
      expect(ladder.isRunning, isTrue);
      expect(ladder.currentRound, 3);
      expect(ladder.divisionById('m')?.categories, ['A', 'B', 'C']);
      expect(ladder.scoringProfile?.bestOf, 1);
    });

    test('perfil inválido vira null (o app não deixa lançar placar)', () {
      final ladder = Ladder.fromMap('x', const {
        'scoringProfile': {'kind': '?'}
      });
      expect(ladder.scoringProfile, isNull);
      expect(ladder.status, LadderStatus.draft);
      expect(ladder.roundDurationDays, 21);
    });
  });

  group('divisionRanking', () {
    final entries = [
      LadderEntry.fromMap(
          'u3', entryMap(uid: 'u3', name: 'Cris', category: 'B', position: 3)),
      LadderEntry.fromMap(
          'u1', entryMap(uid: 'u1', name: 'Ana', category: 'A', position: 1)),
      LadderEntry.fromMap(
          'n1', entryMap(uid: 'n1', name: 'Zeca', category: 'C')),
      LadderEntry.fromMap(
          'n2', entryMap(uid: 'n2', name: 'Beto', category: 'C')),
      LadderEntry.fromMap(
          'x',
          entryMap(
              uid: 'x',
              name: 'Saiu',
              category: 'A',
              position: 2,
              status: 'withdrawn')),
    ];

    test('pela posição; novato sem posição no fim, por nome; quem saiu some',
        () {
      expect(
          divisionRanking(entries).map((e) => e.id), ['u1', 'u3', 'n2', 'n1']);
    });

    test('filtro de categoria', () {
      expect(divisionRanking(entries, category: 'C').map((e) => e.id),
          ['n2', 'n1']);
    });
  });

  group('histórico e resumo', () {
    test('o último movimento sai do histórico', () {
      final up = LadderEntry.fromMap(
          'u1',
          entryMap(
              uid: 'u1',
              name: 'Ana',
              category: 'A',
              position: 1,
              history: [
                {
                  'round': 2,
                  'group': 3,
                  'place': 1,
                  'delta': -2,
                  'position': 9
                },
                {
                  'round': 1,
                  'group': 3,
                  'place': 4,
                  'delta': 2,
                  'position': 12
                },
              ]));
      expect(up.lastRound?.round, 2);
      expect(lastMoveLabel(up), '▲ 2');

      final wo = LadderEntry.fromMap(
          'u2',
          entryMap(uid: 'u2', name: 'Bia', category: 'A', history: [
            {'round': 1, 'delta': 2, 'walkover': true, 'outcome': 'walkover'},
          ]));
      expect(lastMoveLabel(wo), 'W.O. ▼ 2');
      expect(
          lastMoveLabel(LadderEntry.fromMap(
              'n', entryMap(uid: 'n', name: 'N', category: 'C'))),
          isNull);
    });

    test('myLadderSummary: rodando e antes de começar', () {
      final entry = LadderEntry.fromMap(
          'u4', entryMap(uid: 'u4', name: 'Duda', category: 'C', position: 13));
      expect(
        myLadderSummary(MyLadder(ladder: testLadder(), entry: entry),
            day: ladderDayKeyLabel),
        'Rodada 3 · você é o 13º',
      );
      expect(
        myLadderSummary(
          MyLadder(
              ladder: testLadder(status: LadderStatus.draft, currentRound: 0),
              entry: entry),
          day: ladderDayKeyLabel,
        ),
        'Começa seg, 07/12 · você é o 13º',
      );
    });

    test('groupIndexByUid da divisão', () {
      final g = testGroup();
      expect(groupIndexByUid([g], 'm'), {'u1': 2, 'u2': 2, 'u3': 2, 'u4': 2});
      expect(groupIndexByUid([g], 'f'), isEmpty);
    });
  });
}
