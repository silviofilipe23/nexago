import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_bracket_trail.dart';

import '../bracket_plants_fixture.dart';
import 'bracket_plant_simulation.dart';

/// A trilha de cada dupla, em cada uma das plantas reais de dupla eliminação,
/// do sorteio ao fim do torneio.
void main() {
  final sizes = loadBracketPlants().keys.toList()..sort();
  final acronym = RegExp(r'\b[WL]B');

  BracketTrail trailOf(PlantSimulation sim, int seed) => buildBracketTrail(
    categoryMatches: sim.matches,
    athleteTeamIds: {plantTeamId(seed)},
  )!;

  test('torneio encerrado: um campeão, um vice, um 3º e ninguém em jogo', () {
    for (final size in sizes) {
      final sim = simulatePlant(size, playedThrough: 999);
      final outcomes = <BracketTrailOutcome, int>{};
      for (var seed = 1; seed <= size; seed++) {
        final trail = trailOf(sim, seed);
        outcomes.update(trail.outcome, (n) => n + 1, ifAbsent: () => 1);
        expect(trail.current, isNull, reason: 'planta $size, dupla $seed');
        expect(trail.projected, isEmpty, reason: 'planta $size, dupla $seed');
        // Dupla eliminação: ninguém sai com menos de dois jogos.
        expect(
          trail.played.length,
          greaterThanOrEqualTo(2),
          reason: 'planta $size, dupla $seed',
        );
      }
      expect(outcomes[BracketTrailOutcome.champion], 1, reason: 'planta $size');
      expect(outcomes[BracketTrailOutcome.runnerUp], 1, reason: 'planta $size');
      expect(
        outcomes[BracketTrailOutcome.thirdPlace],
        1,
        reason: 'planta $size',
      );
      expect(outcomes[BracketTrailOutcome.inPlay], isNull, reason: 'planta $size');
      expect(
        outcomes[BracketTrailOutcome.awaitingBracket],
        isNull,
        reason: 'planta $size',
      );
    }
  });

  test('em qualquer momento: sem sigla, e quem tem jogo marcado está em jogo', () {
    for (final size in sizes) {
      final total = loadBracketPlants()[size]!.length;
      for (final played in {0, total ~/ 3, total ~/ 2, total * 3 ~/ 4}) {
        final sim = simulatePlant(size, playedThrough: played);
        for (var seed = 1; seed <= size; seed++) {
          final reason = 'planta $size, $played jogados, dupla $seed';
          final trail = trailOf(sim, seed);
          for (final step in trail.steps) {
            expect(step.phaseLabel, isNotEmpty, reason: reason);
            expect(step.phaseLabel, isNot(contains(acronym)), reason: reason);
          }
          expect(
            trail.stoppedAtPhaseLabel ?? '',
            isNot(contains(acronym)),
            reason: reason,
          );

          final id = plantTeamId(seed);
          final hasPending = sim.matches.any(
            (m) => !m.isCompleted && (m.teamAId == id || m.teamBId == id),
          );
          expect(
            trail.outcome == BracketTrailOutcome.inPlay,
            hasPending,
            reason: reason,
          );
          if (!hasPending) continue;

          // O caminho de vitória termina na Final; só um passo sai por
          // derrota. Quem já disputa o 3º lugar não tem mais para onde ir.
          expect(
            trail.steps.last.phaseLabel,
            trail.current?.phaseLabel == '3º lugar' ? '3º lugar' : 'Final',
            reason: reason,
          );
          expect(
            trail.projected.where((s) => s.viaLoss).length,
            lessThanOrEqualTo(1),
            reason: reason,
          );
        }
      }
    }
  });

  test('16 duplas: o caminho de quem cai para a repescagem', () {
    // Perdeu a estreia (#1) e está na repescagem.
    final trail = trailOf(simulatePlant(16, playedThrough: 8, upsets: {1}), 1);
    expect(trail.outcome, BracketTrailOutcome.inPlay);
    expect(trail.losses, 1);
    expect([for (final s in trail.steps) s.phaseLabel], [
      'Principal R1',
      'Repescagem R1',
      'Repescagem R2',
      'Repescagem R3',
      'Repescagem R4',
      'Semifinais',
      'Final',
    ]);
    // Na repescagem não há rede: nenhum passo "se perder".
    expect(trail.projected.any((s) => s.viaLoss), isFalse);
  });

  test('16 duplas: na semifinal, a derrota leva ao 3º lugar', () {
    final trail = trailOf(simulatePlant(16, playedThrough: 26), 1);
    expect(trail.current?.phaseLabel, 'Semifinais');
    expect([for (final s in trail.projected) (s.phaseLabel, s.viaLoss)], [
      ('3º lugar', true),
      ('Final', false),
    ]);
  });
}
