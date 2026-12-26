import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_bracket_trail.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';

import 'bracket_redesign_fixtures.dart';

const _me = 'eu';
const _done = TournamentMatchStatus.completed;
const _live = TournamentMatchStatus.inProgress;
const _canceled = TournamentMatchStatus.canceled;

DateTime _t(int hour) => DateTime.utc(2026, 12, 27, hour);

TournamentMatch _m(
  int number, {
  String type = 'knockout',
  int round = 1,
  String pool = '',
  String a = '',
  String b = '',
  String? descA,
  String? descB,
  String status = TournamentMatchStatus.scheduled,
  String? winner,
  DateTime? time,
  String queue = '',
  (int, String?)? win,
  (int, String?)? loss,
}) => TournamentMatch(
  id: 'm$number',
  tournamentId: 't',
  categoryId: 'c',
  round: round,
  matchType: type,
  poolId: pool,
  teamAId: a,
  teamBId: b,
  teamADescription: descA,
  teamBDescription: descB,
  status: status,
  resultA: '',
  resultB: '',
  isGroupMatch: pool.isNotEmpty,
  matchNumber: number,
  winnerId: winner,
  scheduleTime: time,
  queueStatus: queue,
  winnerAdvanceMatchNumber: win?.$1,
  winnerAdvanceSlot: win?.$2,
  loserAdvanceMatchNumber: loss?.$1,
  loserAdvanceSlot: loss?.$2,
);

/// Jogo de grupo A já encerrado com vitória de [a].
TournamentMatch _group(int number, String a, String b, {String? status}) => _m(
  number,
  type: 'group',
  round: 0,
  pool: 'A',
  a: a,
  b: b,
  status: status ?? _done,
  winner: status == null ? a : null,
);

BracketTrail? _trail(List<TournamentMatch> matches, [Set<String>? teams]) =>
    buildBracketTrail(
      categoryMatches: matches,
      athleteTeamIds: teams ?? {_me},
    );

List<int> _numbers(BracketTrail trail) => [
  for (final s in trail.steps) s.match.matchNumber,
];

/// Dupla eliminação de 8 (planta real): o atleta joga a WB1 #1 e, perdendo,
/// cai para a LB1 #6.
List<TournamentMatch> _doubleElimination({
  String firstStatus = TournamentMatchStatus.scheduled,
  String? firstWinner,
  String lbTeam = '',
}) => [
  _m(1, type: 'WB', a: _me, b: 't2', status: firstStatus, winner: firstWinner, win: (7, 'A'), loss: (6, 'A')),
  _m(2, type: 'WB', a: 't3', b: 't4', status: _live, win: (7, 'B'), loss: (6, 'B')),
  _m(3, type: 'WB', a: 't5', b: 't6', win: (8, 'A'), loss: (5, 'A')),
  _m(4, type: 'WB', a: 't7', b: 't8', win: (8, 'B'), loss: (5, 'B')),
  _m(5, type: 'LB', win: (9, 'A')),
  _m(6, type: 'LB', a: lbTeam, win: (10, 'A')),
  _m(7, type: 'WB', round: 2, win: (11, 'A'), loss: (9, 'B')),
  _m(8, type: 'WB', round: 2, win: (11, 'B'), loss: (10, 'B')),
  _m(9, type: 'LB', round: 2, win: (12, 'A')),
  _m(10, type: 'LB', round: 2, win: (12, 'B')),
  _m(11, type: 'WB', round: 3, win: (14, 'B'), loss: (13, 'B')),
  _m(12, type: 'LB', round: 3, win: (14, 'A'), loss: (13, 'A')),
  _m(13, type: 'Third Place'),
  _m(14, type: 'Final'),
];

void main() {
  group('cenários do canvas', () {
    BracketTrail sample(BracketSampleScenario scenario) => _trail(
      bracketSampleMatches(scenario: scenario),
      {bracketSampleAthleteTeamId},
    )!;

    test('quartas a jogar: jogado, atual e projetados até a final', () {
      final trail = sample(BracketSampleScenario.quarterUpcoming);

      expect(trail.teamId, bracketSampleAthleteTeamId);
      expect(trail.outcome, BracketTrailOutcome.inPlay);
      expect(trail.stoppedAtPhaseLabel, isNull);
      expect(_numbers(trail), [17, 25, 29, 32]);
      expect([for (final s in trail.steps) s.phaseLabel], [
        'Oitavas de final',
        'Quartas de final',
        'Semifinais',
        'Final',
      ]);
      expect([for (final s in trail.steps) s.kind], [
        BracketTrailStepKind.played,
        BracketTrailStepKind.current,
        BracketTrailStepKind.projected,
        BracketTrailStepKind.projected,
      ]);
      expect(trail.steps.first.won, isTrue);
      expect(trail.current!.opponentFeeder, isNull);
      expect(trail.projected.first.opponentFeeder?.matchNumber, 26);
      expect(trail.projected.last.opponentFeeder?.matchNumber, 30);
      expect(trail.projected.any((s) => s.viaLoss || s.isConfirmed), isFalse);
      expect(trail.watchStep?.match.matchNumber, 29);
      expect((trail.wins, trail.losses), (1, 0));
    });

    test('eliminado nas quartas', () {
      final trail = sample(BracketSampleScenario.eliminated);

      expect(trail.outcome, BracketTrailOutcome.eliminated);
      expect(trail.stoppedAtPhaseLabel, 'Quartas de final');
      expect(_numbers(trail), [17, 25]);
      expect(trail.steps.last.won, isFalse);
      expect(trail.current, isNull);
      expect(trail.watchStep, isNull);
    });

    test('campeão', () {
      final trail = sample(BracketSampleScenario.champion);

      expect(trail.outcome, BracketTrailOutcome.champion);
      expect(_numbers(trail), [17, 25, 29, 32]);
      expect((trail.wins, trail.losses), (4, 0));
    });

    test('vice, 3º lugar e 4º lugar na mesma chave encerrada', () {
      final matches = bracketSampleMatches(
        scenario: BracketSampleScenario.champion,
      );

      final runnerUp = _trail(matches, {'team-matos-prates'})!;
      expect(runnerUp.outcome, BracketTrailOutcome.runnerUp);

      final third = _trail(matches, {'team-leal-duarte'})!;
      expect(third.outcome, BracketTrailOutcome.thirdPlace);
      expect(third.steps.last.phaseLabel, '3º lugar');

      final fourth = _trail(matches, {'team-salles-pinto'})!;
      expect(fourth.outcome, BracketTrailOutcome.eliminated);
      expect(fourth.stoppedAtPhaseLabel, 'Disputa de 3º lugar');
    });
  });

  group('sem trilha', () {
    test('espectador e equipe de fora da categoria', () {
      expect(_trail(bracketSampleMatches(), {}), isNull);
      expect(_trail(bracketSampleMatches(), {'outra', '  '}), isNull);
      expect(_trail(const []), isNull);
    });

    test('King of the Court e Rei/Rainha da Praia não são chave', () {
      expect(
        _trail([
          _m(1, type: 'koc_round', a: _me, b: 't2'),
          _m(2, type: 'kob_round', a: _me, b: 't2'),
        ]),
        isNull,
      );
    });
  });

  group('partida atual', () {
    test('chamada > ao vivo > agendada mais próxima > fila', () {
      final waiting = _group(1, _me, 't1', status: 'Scheduled');
      final later = _m(2, type: 'group', pool: 'A', a: _me, b: 't2', time: _t(15));
      final sooner = _m(3, type: 'group', pool: 'A', a: _me, b: 't3', time: _t(12));
      final live = _m(4, type: 'group', pool: 'A', a: _me, b: 't4', status: _live);
      final called = _m(5, type: 'group', pool: 'A', a: _me, b: 't5', time: _t(18), queue: 'on_court');

      int current(List<TournamentMatch> m) =>
          _trail(m)!.current!.match.matchNumber;
      expect(current([waiting, later, sooner, live, called]), 5);
      expect(current([waiting, later, sooner, live]), 4);
      expect(current([waiting, later, sooner]), 3);
      expect(current([waiting]), 1);
    });

    test('bye consumido não é o próximo jogo nem entra na trilha', () {
      final trail = _trail([
        _m(1, a: _me, win: (5, 'A')),
        _m(2, a: 't2', b: 't3', win: (5, 'B')),
        _m(3, a: 't4', b: 't5', win: (6, 'A')),
        _m(4, a: 't6', b: 't7', win: (6, 'B')),
        _m(5, round: 2, a: _me, win: (7, 'A')),
        _m(6, round: 2, win: (7, 'B')),
        _m(7, round: 3, type: 'Final'),
      ])!;
      expect(_numbers(trail), [5, 7]);
      expect(trail.current!.opponentFeeder?.matchNumber, 2);
    });
  });

  group('grupos', () {
    test('jogos do grupo que faltam entram como confirmados', () {
      final trail = _trail([
        _group(1, _me, 't2'),
        _group(2, _me, 't3', status: 'Scheduled'),
        _group(3, _me, 't4', status: 'Scheduled'),
        _m(4, type: 'Final', descA: '1º Grupo A', descB: '2º Grupo A'),
      ])!;
      expect(_numbers(trail), [1, 2, 3]);
      expect(trail.steps.first.phaseLabel, 'Grupo A');
      expect(trail.current!.match.matchNumber, 2);
      expect(trail.projected.single.isConfirmed, isTrue);
    });

    test('grupos e depois mata-mata', () {
      final trail = _trail([
        _m(3, a: _me, b: 't5', win: (5, 'A')),
        _m(4, a: 't6', b: 't7', win: (5, 'B')),
        _m(5, round: 2, type: 'Final'),
        _group(2, 't3', _me),
        _group(1, _me, 't2'),
      ])!;
      expect(_numbers(trail), [1, 2, 3, 5]);
      expect([for (final s in trail.played) s.won], [true, false]);
      expect(trail.current!.phaseLabel, 'Semifinais');
    });

    test('só jogou grupos: aguarda enquanto houver vaga aberta', () {
      final groups = [_group(1, _me, 't2'), _group(2, 't3', _me)];
      expect(_trail(groups)!.outcome, BracketTrailOutcome.awaitingBracket);
      expect(
        _trail([
          ...groups,
          _m(3, type: 'Final', a: 't3', descB: '2º Grupo A'),
        ])!.outcome,
        BracketTrailOutcome.awaitingBracket,
      );
    });

    test('mata-mata fechado sem a dupla: parou nos grupos', () {
      final trail = _trail([
        _group(1, 't2', _me),
        _m(2, a: 't2', b: 't3', win: (4, 'A')),
        _m(3, a: 't4', b: 't5', win: (4, 'B')),
        _m(4, round: 2, type: 'Final'),
      ])!;
      expect(trail.outcome, BracketTrailOutcome.eliminated);
      expect(trail.stoppedAtPhaseLabel, 'Fase de grupos');
    });
  });

  group('dupla eliminação', () {
    test('derrota projeta só o destino imediato, antes do caminho de vitória', () {
      final trail = _trail(_doubleElimination())!;

      expect(_numbers(trail), [1, 6, 7, 11, 14]);
      expect([for (final s in trail.steps) s.viaLoss], [
        false,
        true,
        false,
        false,
        false,
      ]);
      // Sem sigla: principal e repescagem, com a rodada gravada.
      expect([for (final s in trail.steps) s.phaseLabel], [
        'Principal R1',
        'Repescagem R1',
        'Principal R2',
        'Semifinais',
        'Final',
      ]);
      // Os dois adversários possíveis saem do MESMO jogo: vencedor ou perdedor.
      expect(trail.steps[1].opponentFeeder?.matchNumber, 2);
      expect(trail.steps[2].opponentFeeder?.matchNumber, 2);
      // "De olho" segue o caminho de vitória.
      expect(trail.watchStep?.match.matchNumber, 7);
    });

    test('perdeu e a repescagem ainda não recebeu a dupla: não eliminado', () {
      final trail = _trail(
        _doubleElimination(firstStatus: _done, firstWinner: 't2'),
      )!;
      expect(trail.outcome, BracketTrailOutcome.awaitingBracket);
      expect(trail.losses, 1);
    });

    test('na repescagem: segue vivo, com o adversário saindo da WB', () {
      final trail = _trail(
        _doubleElimination(firstStatus: _done, firstWinner: 't2', lbTeam: _me),
      )!;
      expect(trail.outcome, BracketTrailOutcome.inPlay);
      expect(_numbers(trail), [1, 6, 10, 12, 14]);
      expect(trail.current!.opponentFeeder?.matchNumber, 2);
      expect(trail.projected.any((s) => s.viaLoss), isFalse);
    });
  });

  group('fiação e casos de borda', () {
    test('semifinal da eliminação simples: derrota leva ao 3º lugar', () {
      final trail = _trail([
        _m(1, a: _me, b: 't2', win: (3, 'A'), loss: (4, 'A')),
        _m(2, a: 't3', b: 't4', win: (3, 'B'), loss: (4, 'B')),
        _m(3, round: 2, type: 'Final'),
        _m(4, round: 2, type: 'Third Place'),
      ])!;
      expect(_numbers(trail), [1, 4, 3]);
      expect(trail.steps[1].viaLoss, isTrue);
      expect(trail.steps[1].phaseLabel, '3º lugar');
    });

    test('sem fiação não projeta nem inventa alimentador', () {
      final trail = _trail([
        _m(1, a: _me, b: 't2'),
        _m(2, a: 't3', b: 't4'),
        _m(3, round: 2, type: 'Final', descA: 'Vencedor Jogo #1'),
      ])!;
      expect(_numbers(trail), [1]);
      expect(trail.watchStep, isNull);
    });

    test('sem fiação, a vaga "Perdedor Jogo #1" segura a eliminação', () {
      final trail = _trail([
        _m(1, a: _me, b: 't2', status: _done, winner: 't2'),
        _m(2, a: 't3', b: 't4'),
        _m(4, round: 2, type: 'Third Place', descA: 'Perdedor Jogo #1'),
      ])!;
      expect(trail.outcome, BracketTrailOutcome.awaitingBracket);
    });

    test('fiação circular termina', () {
      final trail = _trail([
        _m(1, a: _me, b: 't2', win: (2, 'A')),
        _m(2, round: 2, win: (1, 'A')),
      ])!;
      expect(_numbers(trail), [1, 2]);
    });

    test('alimentador encerrado não é "de olho"; sem slot gravado, ainda é', () {
      List<TournamentMatch> bracket(String status, String? slot) => [
        _m(1, a: _me, b: 't2', win: (3, slot)),
        _m(2, a: 't3', b: 't4', status: status, win: (3, slot)),
        _m(3, round: 2, type: 'Final'),
      ];
      expect(_trail(bracket(_done, 'B'))!.watchStep, isNull);
      // Sem slot gravado, o único outro alimentador ainda responde.
      expect(
        _trail(bracket(_live, null))!.watchStep?.opponentFeeder?.matchNumber,
        2,
      );
    });

    test('cancelada fica na linha do tempo sem contar vitória ou derrota', () {
      final trail = _trail([
        _group(1, _me, 't2', status: _canceled),
        _group(2, _me, 't3'),
      ])!;
      expect(_numbers(trail), [1, 2]);
      expect([for (final s in trail.steps) s.won], [null, true]);
      expect((trail.wins, trail.losses), (1, 0));
    });

    test('encerrada sem vencedor gravado não vira derrota', () {
      final trail = _trail([_m(1, type: 'Final', a: _me, b: 't2', status: _done)])!;
      expect(trail.steps.single.won, isNull);
      expect(trail.outcome, BracketTrailOutcome.awaitingBracket);
    });

    test('final gravada como knockout coroa o campeão', () {
      final trail = _trail([
        _m(1, a: _me, b: 't2', status: _done, winner: _me),
        _m(2, a: 't3', b: 't4', status: _done, winner: 't3'),
        _m(3, round: 2, a: _me, b: 't3', status: _done, winner: _me),
      ])!;
      expect(trail.outcome, BracketTrailOutcome.champion);
      expect(trail.steps.last.phaseLabel, 'Final');
    });
  });
}
