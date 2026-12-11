import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/focus/focus_journey_view.dart';
import 'package:nexago_app/features/tournaments/domain/overall_qualifiers_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';

TournamentMatch _group({
  required String id,
  required String poolId,
  required String a,
  required String b,
  String status = TournamentMatchStatus.completed,
  String? winnerId,
  String categoryId = 'c1',
}) {
  return TournamentMatch(
    id: id,
    tournamentId: 't1',
    categoryId: categoryId,
    round: 1,
    matchType: 'group',
    poolId: poolId,
    teamAId: a,
    teamBId: b,
    status: status,
    resultA: '',
    resultB: '',
    isGroupMatch: true,
    matchNumber: 1,
    winnerId:
        winnerId ?? (status == TournamentMatchStatus.completed ? a : null),
  );
}

TournamentMatch _ko({
  required String id,
  String a = '',
  String b = '',
  int round = 1,
  String? descA,
  String? descB,
}) {
  return TournamentMatch(
    id: id,
    tournamentId: 't1',
    categoryId: 'c1',
    round: round,
    matchType: 'knockout',
    poolId: '',
    teamAId: a,
    teamBId: b,
    status: TournamentMatchStatus.scheduled,
    resultA: '',
    resultB: '',
    isGroupMatch: false,
    matchNumber: 1,
    teamADescription: descA,
    teamBDescription: descB,
  );
}

void main() {
  group('groupQualificationRuleText', () {
    test('por grupo mantém o texto de hoje', () {
      expect(
        groupQualificationRuleText(qualifiersPerGroup: 2),
        'Top 2 de cada grupo avançam.',
      );
      expect(
        groupQualificationRuleText(qualifiersPerGroup: 1),
        'Top 1 de cada grupo avança.',
      );
    });

    test('melhores campanhas troca pela regra geral', () {
      expect(
        groupQualificationRuleText(
          qualifiersPerGroup: 2,
          overallQualifiers: 8,
        ),
        '8 melhores campanhas avançam.',
      );
    });
  });

  group('knockoutTeamIdsOf', () {
    test('junta só quem já está numa partida de mata-mata', () {
      final ids = knockoutTeamIdsOf([
        _group(id: 'g1', poolId: 'A', a: 'a1', b: 'a2'),
        _ko(id: 'k1', a: 'a1', b: 'b1'),
        _ko(id: 'k2', descA: '2ª melhor campanha', descB: '3ª melhor campanha'),
      ]);

      expect(ids, {'a1', 'b1'});
    });

    test('sem mata-mata preenchido devolve vazio', () {
      expect(
        knockoutTeamIdsOf([_group(id: 'g1', poolId: 'A', a: 'a1', b: 'a2')]),
        isEmpty,
      );
    });
  });

  group('knockoutFirstRoundFilled', () {
    test('false sem partida de mata-mata', () {
      expect(
        knockoutFirstRoundFilled([
          _group(id: 'g1', poolId: 'A', a: 'a1', b: 'a2'),
        ]),
        isFalse,
      );
    });

    test('false enquanto alguma vaga da 1ª rodada segue em aberto', () {
      expect(
        knockoutFirstRoundFilled([
          _ko(id: 'k1', a: 'a1', b: 'b1'),
          _ko(id: 'k2', a: 'a2'),
        ]),
        isFalse,
      );
    });

    test('true com a 1ª rodada cheia, mesmo com a final ainda vazia', () {
      expect(
        knockoutFirstRoundFilled([
          _ko(id: 'k1', a: 'a1', b: 'b1'),
          _ko(id: 'k2', a: 'a2', b: 'b2'),
          _ko(id: 'final', round: 2),
        ]),
        isTrue,
      );
    });
  });

  group('overallQualificationOf', () {
    test('classificada = já está numa partida de mata-mata', () {
      final status = overallQualificationOf(
        categoryMatches: [
          _group(id: 'g1', poolId: 'A', a: 'x', b: 'meu'),
          _ko(id: 'k1', a: 'x', b: 'meu'),
        ],
        myTeamIds: const {'meu'},
      );

      expect(status, OverallQualification.qualified);
    });

    test('grupo encerrado mas a chave ainda não fechou: em aberto', () {
      final status = overallQualificationOf(
        categoryMatches: [
          _group(id: 'g1', poolId: 'A', a: 'x', b: 'meu'),
          _group(
            id: 'g2',
            poolId: 'B',
            a: 'y',
            b: 'z',
            status: TournamentMatchStatus.scheduled,
          ),
          _ko(id: 'k1', descA: 'Melhor campanha', descB: '2ª melhor campanha'),
        ],
        myTeamIds: const {'meu'},
      );

      expect(status, OverallQualification.open);
    });

    test('chave fechada sem a dupla, mas o grupo dela ainda joga: em aberto',
        () {
      final status = overallQualificationOf(
        categoryMatches: [
          _group(
            id: 'g1',
            poolId: 'A',
            a: 'x',
            b: 'meu',
            status: TournamentMatchStatus.scheduled,
          ),
          _ko(id: 'k1', a: 'y', b: 'z'),
        ],
        myTeamIds: const {'meu'},
      );

      expect(status, OverallQualification.open);
    });

    test('eliminada = grupo encerrado E 1ª rodada cheia sem a dupla', () {
      final status = overallQualificationOf(
        categoryMatches: [
          _group(id: 'g1', poolId: 'A', a: 'x', b: 'meu'),
          _group(id: 'g2', poolId: 'B', a: 'y', b: 'z'),
          _ko(id: 'k1', a: 'x', b: 'y'),
        ],
        myTeamIds: const {'meu'},
      );

      expect(status, OverallQualification.eliminated);
    });

    test('dupla sem grupo nem mata-mata fica em aberto', () {
      final status = overallQualificationOf(
        categoryMatches: [_ko(id: 'k1', a: 'x', b: 'y')],
        myTeamIds: const {'meu'},
      );

      expect(status, OverallQualification.open);
    });
  });

  group('texto da vaga "Nª melhor campanha"', () {
    test('não é lido como colocação de grupo', () {
      expect(crossingSlotPlace('Melhor campanha'), isNull);
      expect(crossingSlotPlace('5ª melhor campanha'), isNull);
      // O modo por grupo segue como antes.
      expect(crossingSlotPlace('2º Grupo A'), 2);
    });

    test('cruzamento segue vaga em aberto e na ordem do gerador', () {
      final rows = crossingRowsOf(
        [
          _ko(id: 'k1', descA: 'Melhor campanha', descB: '8ª melhor campanha'),
          _ko(
            id: 'k2',
            descA: '2ª melhor campanha',
            descB: '7ª melhor campanha',
          ),
        ],
        'c1',
      );

      expect(rows, hasLength(2));
      final sides = crossingBracketSides(rows.first);
      expect(sides.left, 'Melhor campanha');
      expect(sides.right, '8ª melhor campanha');
    });
  });
}
