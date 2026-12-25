import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/focus/focus_group_view.dart';
import 'package:nexago_app/features/tournaments/domain/focus/focus_scenarios.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_group_standings_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';

import 'focus_passe_fixtures.dart';
import 'focus_passe_grupo_fixtures.dart';

RoundScenario _s({
  required bool won,
  int? rank,
  bool? qualifies,
  String text = '',
}) => RoundScenario(won: won, rank: rank, qualifies: qualifies, text: text);

void main() {
  group('focusGroupVerdictOf', () {
    test('vencer passa e perder não: "Vença e você avança."', () {
      expect(
        focusGroupVerdictOf([
          _s(won: true, rank: 2, qualifies: true),
          _s(won: false, rank: 3, qualifies: false),
        ]),
        'Vença e\nvocê avança.',
      );
    });

    test('perder em aberto não muda o que a vitória garante', () {
      expect(
        focusGroupVerdictOf([
          _s(won: true, rank: 1, qualifies: true),
          _s(won: false),
        ]),
        'Vença e\nvocê avança.',
      );
    });

    test('os dois desfechos passam', () {
      expect(
        focusGroupVerdictOf([
          _s(won: true, rank: 1, qualifies: true),
          _s(won: false, rank: 2, qualifies: true),
        ]),
        'Você avança\nde qualquer jeito.',
      );
    });

    test('sem garantia na vitória, não promete nada', () {
      expect(focusGroupVerdictOf(const []), isNull);
      expect(focusGroupVerdictOf([_s(won: true), _s(won: false)]), isNull);
      expect(
        focusGroupVerdictOf([
          _s(won: true, rank: 1),
          _s(won: false, rank: 3, qualifies: false),
        ]),
        isNull,
      );
    });
  });

  test('focusGroupVerdictOf só promete o desfecho confirmado', () {
    final both = [
      _s(won: true, rank: 1, qualifies: true),
      _s(won: false, rank: 2, qualifies: true),
    ];
    expect(focusGroupVerdictOf(both, holds: ({required won}) => false), isNull);
    expect(
      focusGroupVerdictOf(both, holds: ({required won}) => won),
      'Vença e\nvocê avança.',
    );
  });

  group('focusScenarioFaceOf', () {
    test('avança, com e sem destino declarado', () {
      final s = _s(won: true, rank: 1, qualifies: true, text: '1º do grupo');
      expect(focusScenarioFaceOf(s), (title: 'Avança em 1º', detail: ''));
      expect(focusScenarioFaceOf(s, destination: 'quartas às 14:30'), (
        title: 'Avança em 1º',
        detail: 'Quartas às 14:30',
      ));
    });

    test('fora', () {
      expect(
        focusScenarioFaceOf(
          _s(won: false, rank: 3, qualifies: false, text: '3º do grupo'),
        ),
        (title: 'Fica fora', detail: '3º do grupo'),
      );
    });

    test('fora das vagas, mas com a disputa de 3º pela frente', () {
      final s = _s(won: false, rank: 3, qualifies: false, text: '3º do grupo');
      expect(focusScenarioFaceOf(s, destination: 'disputa 3º lugar às 14:30'), (
        title: 'Termina em 3º',
        detail: 'Disputa 3º lugar às 14:30',
      ));
    });

    test('posição certa, vaga em disputa', () {
      expect(
        focusScenarioFaceOf(
          _s(
            won: true,
            rank: 2,
            text: '2º do grupo · a vaga depende da classificação geral',
          ),
        ),
        (title: '2º do grupo', detail: 'A vaga depende da classificação geral'),
      );
    });

    test('posição em aberto', () {
      expect(
        focusScenarioFaceOf(
          _s(won: false, text: 'Perdendo, sua posição depende do placar.'),
        ),
        (title: 'Em aberto', detail: 'Sua posição depende do placar.'),
      );
    });
  });

  group('focusGroupCutsOf', () {
    List<(int, String, bool)> cuts(
      int rows,
      int qualifiers, {
      int overall = 0,
      int extra = 0,
    }) => [
      for (final c in focusGroupCutsOf(
        rowCount: rows,
        qualifiersPerGroup: qualifiers,
        overallQualifiers: overall,
        extraQualifiers: extra,
      ))
        (c.after, c.label, c.disputed),
    ];

    test('por grupo', () {
      expect(cuts(4, 2), [(2, 'avançam 2', false)]);
      expect(cuts(3, 1), [(1, 'avança 1', false)]);
      expect(cuts(2, 3), [(2, 'avançam 2', false)]);
      expect(cuts(0, 2), isEmpty);
    });

    test('vagas extras: diretos e a colocação disputada', () {
      expect(cuts(4, 3, extra: 4), [
        (2, 'avançam 2', false),
        (3, '+ os 4 melhores 3ºs', true),
      ]);
      expect(cuts(4, 2, extra: 1), [
        (1, 'avança 1', false),
        (2, '+ o melhor 2º', true),
      ]);
      expect(cuts(2, 3, extra: 4), [(2, 'avançam 2', false)]);
    });

    test('melhores campanhas: a posição não corta ninguém', () {
      expect(cuts(4, 2, overall: 8), isEmpty);
    });
  });

  group('focusGroupRoundsOf', () {
    (int, int) rounds(List<TournamentMatchCardViewModel> cards) {
      final r = focusGroupRoundsOf(_matches(cards));
      return (r.closed, r.total);
    }

    test('rodadas gravadas: só fecha com todos os jogos', () {
      expect(rounds(grupoB()), (2, 3));
      expect(rounds(grupoB(othersDone: false)), (2, 3));
      expect(rounds(grupoB(mine: const [(21, 15), (21, 12)])), (3, 3));
      expect(rounds(const []), (0, 0));
    });

    // (duplas, rodadas, jogos por rodada): ímpar tem uma rodada por dupla.
    for (final (teams, total, perRound) in [(3, 3, 1), (4, 3, 2), (5, 5, 2)]) {
      test('grupo de $teams do gerador, round 0', () {
        final ids = [for (var i = 1; i <= teams; i++) 't$i'];
        final games = teams * (teams - 1) ~/ 2;
        for (var done = 0; done <= games; done++) {
          final cards = generatedGroup(
            ids,
            results: {
              for (var n = 1; n <= done; n++) n: const [(21, 15), (21, 15)],
            },
          );
          expect(cards, hasLength(games));
          expect(cards.map((c) => c.match.round).toSet(), {0});
          expect(rounds(cards), (done ~/ perRound, total), reason: '$done');
        }
      });
    }

    test('jogo cancelado não fecha a rodada', () {
      expect(rounds(groupWithCanceled()), (2, 3));
    });
  });

  test('focusGroupIsComplete: o critério do servidor', () {
    bool complete(List<TournamentMatchCardViewModel> cards) =>
        focusGroupIsComplete(_matches(cards));
    expect(complete(const []), isFalse);
    expect(complete(grupoB()), isFalse);
    expect(complete(grupoB(mine: const [(21, 15), (21, 12)])), isTrue);
    expect(complete(groupWithCanceled()), isFalse);
  });

  test('focusAdvanceHoldsOnWalkover', () {
    bool holds(
      List<TournamentMatchCardViewModel> cards, {
      bool won = true,
      int slots = 2,
    }) {
      final pool = _matches(cards);
      return focusAdvanceHoldsOnWalkover(
        poolMatches: pool,
        mine: pool.last,
        myTeamId: myTeam,
        won: won,
        directSlots: slots,
      );
    }

    expect(holds(grupoB()), isTrue);
    expect(holds(grupoB(), won: false), isFalse);
    expect(holds(grupoB(), won: false, slots: 3), isTrue);
    // Outro jogo cancelado: vencer não completa o grupo.
    expect(holds(groupWithCanceled(mineDone: false)), isFalse);

    // Os extremos jogados concordam no 2º lugar; o W.O. derruba para fora.
    final trap = _matches(walkoverTrap());
    final win = roundScenariosOf(
      matches: trap,
      poolId: 'B',
      myTeamId: myTeam,
      myMatchId: trap.last.id,
      qualifiersPerGroup: 2,
    ).first;
    expect((win.won, win.rank, win.qualifies), (true, 2, true));
    expect(holds(walkoverTrap()), isFalse);

    // O placar que `walkoverFields` grava dá a mesma tabela da simulação.
    final recorded = [
      ...trap.take(5),
      groupGame(
        myTeam,
        'rl',
        number: 6,
        round: 0,
        bestOf: 1,
        walkover: true,
      ).match,
    ];
    expect(computePoolStandings('B', teamIdsInPool(recorded), recorded), [
      'bd',
      'rl',
      'tg',
      myTeam,
    ]);
  });
}

List<TournamentMatch> _matches(List<TournamentMatchCardViewModel> cards) => [
  for (final c in cards) c.match,
];
