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

    test('vaga certa, posição não', () {
      const text = 'A posição depende do placar.';
      expect(focusScenarioFaceOf(_s(won: true, qualifies: true, text: text)), (
        title: 'Avança',
        detail: text,
      ));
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

  test('focusScenariosCheckedByWalkover', () {
    List<(bool, int?, bool?, String)> checked(
      List<TournamentMatchCardViewModel> cards, {
      int slots = 2,
      int overall = 0,
      int extra = 0,
    }) {
      final pool = _matches(cards);
      return [
        for (final s in focusScenariosCheckedByWalkover(
          roundScenariosOf(
            matches: pool,
            poolId: 'B',
            myTeamId: myTeam,
            myMatchId: pool.last.id,
            qualifiersPerGroup: slots,
            overallQualifiers: overall,
            extraQualifiers: extra,
          ),
          poolMatches: pool,
          mine: pool.last,
          myTeamId: myTeam,
          qualifiersPerGroup: slots,
          overallQualifiers: overall,
          extraQualifiers: extra,
        ))
          (s.won, s.rank, s.qualifies, s.text),
      ];
    }

    // O W.O. não muda nada: os cenários passam como vieram.
    expect(checked(grupoB()), [
      (true, 2, true, '2º do grupo'),
      (false, 3, false, '3º do grupo'),
    ]);

    // Outro jogo cancelado: nem vencer completa o grupo.
    const noResult =
        'O grupo tem jogo sem resultado: a posição ainda pode mudar.';
    expect(checked(groupWithCanceled(mineDone: false)), [
      (true, null, null, noResult),
      // Já vinha em aberto do domínio.
      (false, null, null, 'Perdendo, sua posição depende do placar.'),
    ]);

    // Os extremos jogados concordam no 2º lugar; o W.O. derruba para o 4º.
    final trap = _matches(walkoverTrap());
    final win = roundScenariosOf(
      matches: trap,
      poolId: 'B',
      myTeamId: myTeam,
      myMatchId: trap.last.id,
      qualifiersPerGroup: 2,
    ).first;
    expect((win.won, win.rank, win.qualifies), (true, 2, true));
    expect(checked(walkoverTrap()), [
      (true, null, null, 'Depende do placar: por W.O. a vaga não é garantida.'),
      (false, 4, false, '4º do grupo'),
    ]);
    // Só a posição muda, a vaga não.
    const rankOnly = 'A posição depende do placar.';
    expect(checked(walkoverTrap(), slots: 4).first, (
      true,
      null,
      true,
      rankOnly,
    ));
    // Sem vaga, ou vaga que depende dos outros grupos: nada fica certo.
    const moved = 'Depende do placar: por W.O. a posição muda.';
    for (final s in [
      checked(walkoverTrap(), slots: 1).first,
      checked(walkoverTrap(), overall: 8).first,
      checked(walkoverTrap(), extra: 1).first,
    ]) {
      expect(s, (true, null, null, moved));
    }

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
