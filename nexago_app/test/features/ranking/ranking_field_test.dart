import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/ranking/domain/ranking_field.dart';
import 'package:nexago_app/features/ranking/domain/ranking_list_models.dart';
import 'package:nexago_app/features/ranking/domain/ranking_movement.dart';

RankingListEntry _entry(
  int rank,
  int points, {
  int? before,
  RankingFormatFilter? format,
}) =>
    RankingListEntry(
      rank: rank,
      points: points,
      pointsBeforeLastStage: before,
      tournamentsCount: 1,
      displayName: 'A$rank',
      subtitle: '',
      isCurrentUser: false,
      teamFormat: format,
    );

void main() {
  group('rankingTopPercent', () {
    test('arredonda para cima: nunca promete faixa melhor que a real', () {
      expect(rankingTopPercent(rank: 14, total: 248), 6); // 5,6%
      expect(rankingTopPercent(rank: 1, total: 248), 1); // 0,4%
      expect(rankingTopPercent(rank: 3, total: 248), 2); // 1,2%
    });

    test('percentual exato não ganha um ponto por erro de double', () {
      for (var rank = 1; rank <= 50; rank++) {
        expect(rankingTopPercent(rank: rank, total: 100), rank);
      }
    });

    test('ranking pequeno não tem percentual', () {
      expect(rankingTopPercent(rank: 1, total: 19), isNull);
      expect(rankingTopPercent(rank: 1, total: 20), 5);
      expect(rankingTopPercent(rank: 1, total: 0), isNull);
    });

    test('da metade para baixo não se mostra', () {
      expect(rankingTopPercent(rank: 100, total: 200), 50);
      expect(rankingTopPercent(rank: 101, total: 200), isNull);
    });

    test('posição fora do recorte', () {
      expect(rankingTopPercent(rank: 0, total: 100), isNull);
      expect(rankingTopPercent(rank: 101, total: 100), isNull);
    });
  });

  group('rankingFieldLabel', () {
    const athletes = RankingPageFilter();
    const teams = RankingPageFilter(mode: RankingListMode.teams);

    test('atletas, com singular', () {
      expect(
        rankingFieldLabel(filter: athletes, entries: const []),
        '0 atletas',
      );
      expect(
        rankingFieldLabel(filter: athletes, entries: [_entry(1, 10)]),
        '1 atleta',
      );
    });

    test('equipes usam a unidade do recorte', () {
      final duplas = [
        for (var r = 1; r <= 2; r++)
          _entry(r, 10, format: RankingFormatFilter.dupla),
      ];
      expect(rankingFieldLabel(filter: teams, entries: duplas), '2 duplas');
      expect(
        rankingFieldLabel(
          filter: teams,
          entries: [...duplas, _entry(3, 5, format: RankingFormatFilter.trio)],
        ),
        '3 equipes',
      );
    });
  });

  group('rankingLastStageChange', () {
    test('subiu, desceu, manteve, estreou e etapa desconhecida', () {
      final entries = [
        _entry(1, 500, before: 300),
        _entry(2, 400, before: 400),
        _entry(3, 200, before: 200),
        _entry(4, 100, before: 0),
        _entry(5, 50),
      ];
      final changes = [
        for (final e in entries) rankingLastStageChange(e, entries),
      ];
      expect([for (final c in changes) c.movement], [1, -1, 0, null, null]);
      expect([for (final c in changes) c.debut].indexOf(true), 3);
      expect([for (final c in changes) rankingStageChangeSpoken(c)], [
        'subiu 1 posição',
        'desceu 1 posição',
        'manteve a posição',
        'estreou na última etapa',
        null,
      ]);
    });
  });
}
