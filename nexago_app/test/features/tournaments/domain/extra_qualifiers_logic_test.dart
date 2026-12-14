import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/extra_qualifiers_logic.dart';
import 'package:nexago_app/features/tournaments/domain/focus/focus_campaign_ended.dart';
import 'package:nexago_app/features/tournaments/domain/focus/focus_scenarios.dart';
import 'package:nexago_app/features/tournaments/domain/focus/focus_views_logic.dart';
import 'package:nexago_app/features/tournaments/domain/overall_qualifiers_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_group_standings_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_set.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';

/// "N por grupo + os X melhores Q-ésimos" (`extraQualifiers`). Fixture: 3
/// grupos de 3 (A, B, C), Q = 3, X = 2 → passam 1º e 2º de todo grupo + os 2
/// melhores 3ºs (6 + 2 = 8). Os 3ºs perdem os dois jogos; o que separa é o
/// saldo de pontos por jogo: A3 −1, C3 −3, B3 −11 → passam A3 e C3.
const _q = 3;
const _x = 2;

var _seq = 0;

TournamentMatch _group(
  String poolId,
  String a,
  String b, {
  int scoreA = 21,
  int scoreB = 15,
  bool pending = false,
}) {
  _seq++;
  return TournamentMatch(
    id: 'g$_seq',
    tournamentId: 't1',
    categoryId: 'c1',
    round: 1,
    matchType: 'group',
    poolId: poolId,
    teamAId: a,
    teamBId: b,
    status: pending
        ? TournamentMatchStatus.scheduled
        : TournamentMatchStatus.completed,
    resultA: '',
    resultB: '',
    isGroupMatch: true,
    matchNumber: _seq,
    winnerId: pending ? null : a,
    sets: pending ? const [] : [TournamentMatchSet(a: scoreA, b: scoreB)],
  );
}

TournamentMatch _ko(String id, {String a = '', String b = ''}) =>
    TournamentMatch(
      id: id,
      tournamentId: 't1',
      categoryId: 'c1',
      round: 1,
      matchType: 'knockout',
      poolId: '',
      teamAId: a,
      teamBId: b,
      status: TournamentMatchStatus.scheduled,
      resultA: '',
      resultB: '',
      isGroupMatch: false,
      matchNumber: 100,
    );

/// Grupo de 3: x1 vence todos, x2 vence x3. [thirdLoss] = placar do 3º nas
/// duas derrotas.
List<TournamentMatch> _pool(
  String pool, {
  required int thirdLoss,
  bool lastPending = false,
}) =>
    [
      _group(pool, '${pool}1', '${pool}2'),
      _group(pool, '${pool}1', '${pool}3', scoreB: thirdLoss),
      _group(pool, '${pool}2', '${pool}3',
          scoreB: thirdLoss, pending: lastPending),
    ];

List<TournamentMatch> _allGroupsDone() => [
      ..._pool('A', thirdLoss: 20), // A3: −1 por jogo
      ..._pool('B', thirdLoss: 10), // B3: −11 por jogo
      ..._pool('C', thirdLoss: 18), // C3: −3 por jogo
    ];

/// Grupo C ainda com o último jogo por fazer.
List<TournamentMatch> _groupCOpen() => [
      ..._pool('A', thirdLoss: 20),
      ..._pool('B', thirdLoss: 10),
      ..._pool('C', thirdLoss: 18, lastPending: true),
    ];

List<TournamentPoolStandingsGroup> _standings(
  List<TournamentMatch> matches, {
  int overall = 0,
}) =>
    buildPoolStandingsGroups(
      poolMatches: matches.where((m) => m.poolId.isNotEmpty).toList(),
      cardsById: const {},
      qualifiersPerGroup: _q,
      athleteTeamIds: const {},
      overallQualifiers: overall,
      extraQualifiers: _x,
      knockoutTeamIds: knockoutTeamIdsOf(matches),
    );

Set<String> _green(List<TournamentPoolStandingsGroup> groups) => {
      for (final g in groups)
        for (final r in g.rows)
          if (r.qualifies) r.teamId,
    };

OverallQualification _status(List<TournamentMatch> matches, String team) =>
    extraQualificationOf(
      categoryMatches: matches,
      myTeamIds: {team},
      qualifiersPerGroup: _q,
      extraQualifiers: _x,
    );

bool _ended(
  List<TournamentMatch> matches,
  String team, {
  int overall = 0,
}) =>
    athleteFocusCampaignEnded(
      matches: matches,
      categoryId: 'c1',
      myTeamIds: {team},
      isDoubleElimination: false,
      qualifiersPerGroup: _q,
      overallQualifiers: overall,
      extraQualifiers: _x,
    );

void main() {
  group('textos da regra', () {
    test('2 por grupo + os 4 melhores 3ºs', () {
      expect(
        extraQualifiersRuleText(qualifiersPerGroup: 3, extraQualifiers: 4),
        '2 por grupo + os 4 melhores 3ºs avançam.',
      );
      expect(
        groupQualificationRuleText(qualifiersPerGroup: 3, extraQualifiers: 4),
        '2 por grupo + os 4 melhores 3ºs avançam.',
      );
      expect(
        extraQualifiersAdvancingText(qualifiersPerGroup: 3, extraQualifiers: 4),
        'os 2 primeiros e os 4 melhores 3ºs',
      );
    });

    test('singular: 1 por grupo + o melhor 2º', () {
      expect(
        extraQualifiersRuleText(qualifiersPerGroup: 2, extraQualifiers: 1),
        '1 por grupo + o melhor 2º avançam.',
      );
      expect(
        extraQualifiersAdvancingText(qualifiersPerGroup: 2, extraQualifiers: 1),
        'o 1º e o melhor 2º',
      );
    });

    test('melhores campanhas vencem as vagas extras; sem X, Top N', () {
      expect(
        groupQualificationRuleText(
          qualifiersPerGroup: 3,
          overallQualifiers: 8,
          extraQualifiers: 4,
        ),
        '8 melhores campanhas avançam.',
      );
      expect(
        groupQualificationRuleText(qualifiersPerGroup: 3),
        'Top 3 de cada grupo avançam.',
      );
    });
  });

  group('rankPlaceAcrossGroups', () {
    test('ordena os 3ºs pelo saldo de pontos por jogo', () {
      final groups = _standings(_allGroupsDone());
      expect(rankPlaceAcrossGroups(groups, 3), ['A3', 'C3', 'B3']);
    });

    test('empate total: decide a ordem dos grupos', () {
      final matches = [
        ..._pool('A', thirdLoss: 15),
        ..._pool('B', thirdLoss: 15),
      ];
      expect(rankPlaceAcrossGroups(_standings(matches), 3), ['A3', 'B3']);
    });

    test('média por jogo: grupo maior não leva vantagem pelo total', () {
      // Grupo A de 4: o 3º (A3) vence 1 de 3 (aproveitamento 1/3). Grupo B de
      // 3: o 3º perde os dois (0). A3 é melhor mesmo com mais derrotas.
      final matches = [
        _group('A', 'A1', 'A2'),
        _group('A', 'A1', 'A3'),
        _group('A', 'A1', 'A4'),
        _group('A', 'A2', 'A3'),
        _group('A', 'A2', 'A4'),
        _group('A', 'A3', 'A4'),
        ..._pool('B', thirdLoss: 20),
      ];
      expect(rankPlaceAcrossGroups(_standings(matches), 3), ['A3', 'B3']);
    });
  });

  group('zona verde (buildPoolStandingsGroups)', () {
    test('todos os grupos encerrados: 1º, 2º e os 2 melhores 3ºs', () {
      expect(
        _green(_standings(_allGroupsDone())),
        {'A1', 'A2', 'B1', 'B2', 'C1', 'C2', 'A3', 'C3'},
      );
    });

    test('grupo em andamento: nenhum 3º é verde ainda', () {
      final groups = _standings(_groupCOpen());
      final thirds = [
        for (final g in groups)
          for (final r in g.rows)
            if (r.rank == _q) r,
      ];
      expect(thirds, hasLength(3));
      expect(thirds.where((r) => r.qualifies), isEmpty);
      expect(
        _green(groups).containsAll({'A1', 'A2', 'B1', 'B2'}),
        isTrue,
      );
    });

    test('3º já escalado no mata-mata fica verde mesmo com grupo aberto', () {
      final matches = [..._groupCOpen(), _ko('k1', a: 'A1', b: 'A3')];
      expect(_green(_standings(matches)), contains('A3'));
    });

    test('melhores campanhas vencem: só quem está no mata-mata', () {
      final green = _green(_standings(_allGroupsDone(), overall: 8));
      expect(green, isEmpty);
    });
  });

  group('extraQualificationOf', () {
    test('3º entre os melhores com tudo encerrado: classificado', () {
      expect(_status(_allGroupsDone(), 'A3'), OverallQualification.qualified);
      expect(_status(_allGroupsDone(), 'C3'), OverallQualification.qualified);
    });

    test('3º fora dos melhores com tudo encerrado: eliminado', () {
      expect(_status(_allGroupsDone(), 'B3'), OverallQualification.eliminated);
    });

    test('3º com outro grupo em andamento: em aberto', () {
      expect(_status(_groupCOpen(), 'B3'), OverallQualification.open);
      expect(_status(_groupCOpen(), 'A3'), OverallQualification.open);
    });

    test('2º com o grupo encerrado classifica, mesmo com outros abertos', () {
      expect(_status(_groupCOpen(), 'B2'), OverallQualification.qualified);
    });

    test('1ª rodada do mata-mata cheia sem o 3º: eliminado', () {
      final matches = [
        ..._groupCOpen(),
        _ko('k1', a: 'A1', b: 'B2'),
        _ko('k2', a: 'B1', b: 'C2'),
      ];
      expect(_status(matches, 'B3'), OverallQualification.eliminated);
    });
  });

  group('campanha encerrada no Focus', () {
    test('3º que passa: campanha segue', () {
      expect(_ended(_allGroupsDone(), 'A3'), isFalse);
    });

    test('3º que não passa: campanha encerrada', () {
      expect(_ended(_allGroupsDone(), 'B3'), isTrue);
    });

    test('3º com outro grupo em andamento: ainda não encerra', () {
      expect(_ended(_groupCOpen(), 'B3'), isFalse);
    });

    test('2º nunca é eliminado pela fase de grupos', () {
      expect(_ended(_allGroupsDone(), 'B2'), isFalse);
      expect(_ended(_groupCOpen(), 'B2'), isFalse);
    });

    test('4º (abaixo de Q) continua eliminado', () {
      final matches = [
        _group('A', 'A1', 'A2'),
        _group('A', 'A1', 'A3'),
        _group('A', 'A1', 'A4'),
        _group('A', 'A2', 'A3'),
        _group('A', 'A2', 'A4'),
        _group('A', 'A3', 'A4'),
        ..._pool('B', thirdLoss: 10),
      ];
      expect(_ended(matches, 'A4'), isTrue);
    });

    test('overallQualifiers vence: 3º fora dos melhores não é eliminado sem '
        'a chave fechar', () {
      expect(_ended(_allGroupsDone(), 'B3', overall: 8), isFalse);
    });
  });

  group('nota e cenários do Focus', () {
    FocusViewContext ctx(List<TournamentMatch> matches) {
      final groups = _standings(matches);
      return FocusViewContext(
        matches: matches,
        myTeamIds: const {},
        duoNameOf: (id, [fallback]) => id,
        standingsOf: (pool) =>
            groups.firstWhere((g) => g.poolId == pool).rows,
        nextMatch: null,
      );
    }

    QualificationNote? note(List<TournamentMatch> matches, String pool,
            String team) =>
        qualificationNoteOf(
          ctx(matches),
          pool,
          _q,
          team,
          extraQualifiers: _x,
        );

    test('3º que passa: avançou', () {
      final n = note(_allGroupsDone(), 'C', 'C3')!;
      expect(n.tone, QualificationTone.win);
      expect(n.text, 'Grupo encerrado em 3º. Você avançou para o mata-mata.');
    });

    test('3º que não passa: explica as vagas dos 3ºs', () {
      final n = note(_allGroupsDone(), 'B', 'B3')!;
      expect(n.tone, QualificationTone.neutral);
      expect(
        n.text,
        'Grupo encerrado em 3º. Passavam os 2 melhores 3ºs entre todos os '
        'grupos.',
      );
    });

    test('3º com outro grupo jogando: em disputa', () {
      final n = note(_groupCOpen(), 'B', 'B3')!;
      expect(n.tone, QualificationTone.neutral);
      expect(n.text, contains('comparação entre os grupos'));
    });

    test('grupo em andamento: regra completa', () {
      final n = note(_groupCOpen(), 'C', 'C3')!;
      expect(n.text, startsWith('Você está em '));
      expect(
        n.text,
        endsWith('Falta 1 partida no grupo — avançam os 2 primeiros e os 2 '
            'melhores 3ºs.'),
      );
    });

    test('cenário que termina em 3º fica sem veredito', () {
      final matches = _groupCOpen();
      final pending = matches.firstWhere(
        (m) => m.status == TournamentMatchStatus.scheduled,
      );
      // C2 × C3 pendente: perdendo, C3 termina em 3º (em disputa); vencendo,
      // termina em 2º (classificado direto).
      final scenarios = roundScenariosOf(
        matches: matches,
        poolId: 'C',
        myTeamId: 'C3',
        myMatchId: pending.id,
        qualifiersPerGroup: _q,
        extraQualifiers: _x,
      );
      final losing = scenarios.firstWhere((s) => !s.won);
      expect(losing.rank, 3);
      expect(losing.qualifies, isNull);
      expect(losing.text, contains('depende dos 3ºs dos outros grupos'));
      final winning = scenarios.firstWhere((s) => s.won);
      expect(winning.rank, 2);
      expect(winning.qualifies, isTrue);
    });
  });
}
