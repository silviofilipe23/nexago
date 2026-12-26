import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_bracket_rounds.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_bracket_tracks.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';

import '../bracket_plants_fixture.dart';
import 'bracket_plant_simulation.dart';
import 'bracket_redesign_fixtures.dart';

const _me = 'eu';
const _done = TournamentMatchStatus.completed;

TournamentMatch _m(
  int number, {
  String type = 'knockout',
  int round = 1,
  String pool = '',
  String a = '',
  String b = '',
  String status = TournamentMatchStatus.scheduled,
  String? winner,
  (int, String)? win,
}) => TournamentMatch(
  id: 'm$number',
  tournamentId: 't',
  categoryId: 'c',
  round: round,
  matchType: type,
  poolId: pool,
  teamAId: a,
  teamBId: b,
  status: status,
  resultA: '',
  resultB: '',
  isGroupMatch: pool.isNotEmpty,
  matchNumber: number,
  winnerId: winner,
  winnerAdvanceMatchNumber: win?.$1,
  winnerAdvanceSlot: win?.$2,
);

BracketRounds _rounds(
  List<TournamentMatch> matches, {
  Set<String> teams = const {},
  bool includeGroups = true,
}) => buildBracketRounds(
  categoryMatches: matches,
  athleteTeamIds: teams,
  includeGroups: includeGroups,
);

List<int> _numbers(BracketRoundsPhase phase) => [
  for (final m in phase.matches) m.matchNumber,
];

List<String> _shortLabels(BracketRounds rounds) => [
  for (final p in rounds.phases) p.shortLabel,
];

void main() {
  group('cenários do canvas', () {
    const athlete = {bracketSampleAthleteTeamId};

    test('quartas a jogar: 4 fases, abre nas quartas', () {
      final rounds = _rounds(bracketSampleMatches(), teams: athlete);
      final phases = rounds.phases;

      expect([for (final p in phases) p.label], [
        'Oitavas de final',
        'Quartas de final',
        'Semifinais',
        'Final',
      ]);
      expect(_shortLabels(rounds), ['Oitavas', 'Quartas', 'Semi', 'Final']);
      expect([for (final p in phases) p.key], [
        'knockout:1',
        'knockout:2',
        'knockout:3',
        BracketRoundsPhase.finalsKey,
      ]);
      expect([for (final p in phases) p.status], [
        BracketRoundsPhaseStatus.done,
        BracketRoundsPhaseStatus.live,
        BracketRoundsPhaseStatus.upcoming,
        BracketRoundsPhaseStatus.upcoming,
      ]);
      expect([for (final p in phases) p.hasAthleteMatch], [
        true,
        true,
        false,
        false,
      ]);
      expect(phases[0].advanceIndex, [0, 0, 1, 1, 2, 2, 3, 3]);
      expect(phases[1].advanceIndex, [0, 0, 1, 1]);
      expect(phases[2].advanceIndex, [0, 0]);
      expect(phases[3].advanceIndex, [null, null]);
      expect(phases[3].kind, BracketRoundsPhaseKind.finals);
      expect(_numbers(phases[3]), [32, 31]);
      expect(rounds.initialPhaseIndex, 1);
      expect(rounds.athleteMatchId, 'm25');
      expect(rounds.phaseIndexOfMatch('m31'), 3);
    });

    test('eliminado: abre na fase ao vivo e foca o último jogo dele', () {
      final rounds = _rounds(
        bracketSampleMatches(scenario: BracketSampleScenario.eliminated),
        teams: athlete,
      );
      expect(rounds.initialPhaseIndex, 1);
      expect(rounds.athleteMatchId, 'm25');
    });

    test('tudo encerrado: abre na decisão', () {
      final rounds = _rounds(
        bracketSampleMatches(scenario: BracketSampleScenario.champion),
        teams: athlete,
      );
      expect(rounds.initialPhaseIndex, 3);
      expect(rounds.athleteMatchId, 'm32');
    });

    test('espectador: fase ao vivo, sem "Meu jogo"', () {
      final rounds = _rounds(bracketSampleMatches());
      expect(rounds.initialPhaseIndex, 1);
      expect(rounds.athleteMatchId, isNull);
      expect(rounds.phases.any((p) => p.hasAthleteMatch), isFalse);
    });
  });

  test('lista vazia', () {
    final rounds = _rounds(const []);
    expect(rounds.isEmpty, isTrue);
    expect(rounds.initialPhaseIndex, 0);
  });

  group('ordem e fiação', () {
    test('cruzamento fora de ordem é resolvido a partir da decisão', () {
      final rounds = _rounds([
        _m(1, win: (6, 'B')),
        _m(2, win: (5, 'B')),
        _m(3, win: (6, 'A')),
        _m(4, win: (5, 'A')),
        _m(5, round: 2, win: (7, 'B')),
        _m(6, round: 2, win: (7, 'A')),
        _m(7, round: 3, type: 'Final'),
      ]);
      expect(_numbers(rounds.phases[1]), [6, 5]);
      expect(_numbers(rounds.phases[0]), [3, 1, 4, 2]);
      expect(rounds.phases[0].advanceIndex, [0, 0, 1, 1]);
    });

    test('sem fiação: por número, com pareamento posicional até a final', () {
      final rounds = _rounds([
        for (final n in [4, 2, 1, 3]) _m(n),
        _m(6, round: 2),
        _m(5, round: 2),
        _m(8, round: 3, type: 'Third Place'),
        _m(7, round: 3, type: 'Final'),
      ]);
      expect(_numbers(rounds.phases[0]), [1, 2, 3, 4]);
      expect(rounds.phases[0].advanceIndex, [0, 0, 1, 1]);
      expect(rounds.phases[1].advanceIndex, [0, 0]);
      expect(_numbers(rounds.phases[2]), [7, 8]);
    });

    test('sem fiação e sem metade exata: nenhuma ligação', () {
      final rounds = _rounds([
        for (final n in [1, 2, 3]) _m(n),
        _m(4, round: 2),
        _m(5, round: 2),
        _m(6, round: 3, type: 'Final'),
      ]);
      expect(rounds.phases[0].advanceIndex, [null, null, null]);
    });

    test('knockout puro: a última rodada de um jogo é a decisão', () {
      final rounds = _rounds([
        _m(1, win: (3, 'A')),
        _m(2, win: (3, 'B')),
        _m(3, round: 2),
      ]);
      expect(_shortLabels(rounds), ['Semi', 'Final']);
      expect(rounds.phases.last.label, 'Final');
      expect(rounds.phases.last.key, BracketRoundsPhase.finalsKey);
      expect(rounds.phases.last.kind, BracketRoundsPhaseKind.finals);
      expect(rounds.phases.first.advanceIndex, [0, 0]);
    });

    test('Final sem 3º lugar ainda é a página de decisão', () {
      final rounds = _rounds([_m(1, type: 'Final')]);
      expect(rounds.phases.single.kind, BracketRoundsPhaseKind.finals);
      expect(rounds.phases.single.advanceIndex, [null]);
    });

    test('Final, Grand Final e 3º lugar na mesma página', () {
      final rounds = _rounds([
        _m(1, type: 'Third Place'),
        _m(2, type: 'Final', win: (3, 'A')),
        _m(3, type: 'Grand Final'),
      ]);
      expect(_numbers(rounds.phases.single), [2, 3, 1]);
      expect(rounds.phases.single.advanceIndex, [null, null, null]);
    });
  });

  group('dupla eliminação', () {
    const winners = BracketTrack.winners;
    const losers = BracketTrack.losers;

    test('planta de 8: uma sequência por chave, semifinais e decisão comuns', () {
      final rounds = _rounds(loadBracketPlants()[8]!);
      final main = rounds.tracks[winners]!;
      final repechage = rounds.tracks[losers]!;

      expect(rounds.hasTracks, isTrue);
      expect(_shortLabels(main), ['R1', 'R2', 'Semi', 'Final']);
      expect(_shortLabels(repechage), ['R1', 'R2', 'Semi', 'Final']);
      expect([for (final p in main.phases) p.label], [
        'Rodada 1',
        'Rodada 2',
        'Semifinais',
        'Final',
      ]);
      expect([for (final p in main.phases) p.track], [
        winners,
        winners,
        null,
        null,
      ]);
      expect([for (final p in repechage.phases) p.key], [
        'LB:1',
        'LB:2',
        BracketRoundsPhase.semifinalsKey,
        BracketRoundsPhase.finalsKey,
      ]);
      expect(main.phases[1].standaloneLabel, 'Principal R2');
      expect(repechage.phases[0].standaloneLabel, 'Repescagem R1');
      expect(main.phases[2].standaloneLabel, 'Semi');

      // A página vizinha é a fase para onde o vencedor vai.
      expect(_numbers(main.phases[0]), [1, 2, 3, 4]);
      expect(main.phases[0].advanceIndex, [0, 0, 1, 1]);
      expect(main.phases[1].advanceIndex, [0, 0]);
      expect(repechage.phases[0].advanceIndex, [0, 1]);
      expect(repechage.phases[1].advanceIndex, [0, 0]);
      // A semifinal que a chave alimenta vem primeiro; as duas vão à Final.
      expect(_numbers(main.phases[2]), [11, 12]);
      expect(_numbers(repechage.phases[2]), [12, 11]);
      expect(main.phases[2].advanceIndex, [0, 0]);
      expect(repechage.phases[2].advanceIndex, [0, 0]);
      expect(_numbers(main.phases.last), [14, 13]);
      // As sequências de dentro não se aninham.
      expect(main.hasTracks, isFalse);
    });

    test('planta de 12: as semifinais já cruzam as duas chaves', () {
      final rounds = _rounds(loadBracketPlants()[12]!);
      final main = rounds.tracks[winners]!;
      final repechage = rounds.tracks[losers]!;
      expect(_shortLabels(main), ['R1', 'R2', 'R3', 'Semi', 'Final']);
      expect(_shortLabels(repechage), ['R1', 'R2', 'R3', 'Semi', 'Final']);
      expect(_numbers(main.phases[3]), [19, 20]);
      // Cada chave manda uma dupla para cada semifinal.
      expect(main.phases[2].advanceIndex.toSet(), {0, 1});
      expect(repechage.phases[2].advanceIndex.toSet(), {0, 1});
    });

    test('a rodada leva o número gravado, mesmo quando a planta pula um', () {
      final repechage = _rounds(loadBracketPlants()[11]!).tracks[losers]!;
      expect(_shortLabels(repechage), ['R1', 'R3', 'R4', 'Semi', 'Final']);
      expect(repechage.phases[1].label, 'Rodada 3');
    });

    test('toda planta: nada se perde, nenhuma sigla, ligação fiel', () {
      final acronym = RegExp(r'\b[WL]B');
      loadBracketPlants().forEach((size, plant) {
        final rounds = _rounds(plant);
        expect(rounds.tracks.keys, BracketTrack.values, reason: 'planta $size');

        final shown = <String>{};
        for (final entry in rounds.tracks.entries) {
          final track = entry.key;
          final phases = entry.value.phases;
          final reason = 'planta $size, ${track.label}';

          expect(phases.last.kind, BracketRoundsPhaseKind.finals, reason: reason);
          final semifinals = phases[phases.length - 2];
          expect(semifinals.key, BracketRoundsPhase.semifinalsKey, reason: reason);
          expect(semifinals.matches, hasLength(2), reason: reason);
          expect(semifinals.advanceIndex, [0, 0], reason: reason);

          for (var i = 0; i < phases.length; i++) {
            final phase = phases[i];
            shown.addAll(phase.matches.map((m) => m.id));
            expect(phase.label, isNot(contains(acronym)), reason: reason);
            expect(phase.shortLabel, isNot(contains(acronym)), reason: reason);
            if (phase.track != null) {
              expect(phase.track, track, reason: reason);
              expect(
                phase.matches.map(bracketTrackOf).toSet(),
                {track},
                reason: reason,
              );
            }

            for (var j = 0; j < phase.matches.length; j++) {
              final match = phase.matches[j];
              final target = phase.advanceIndex[j];
              if (target == null) {
                // Só a decisão não leva a lugar nenhum. A exceção é a prévia
                // da planta de 25 (#10), que alimenta um jogo da mesma rodada.
                final isPlayIn = size == 25 && match.matchNumber == 10;
                expect(
                  phase.kind == BracketRoundsPhaseKind.finals || isPlayIn,
                  isTrue,
                  reason: '$reason, jogo #${match.matchNumber} sem ligação',
                );
                continue;
              }
              expect(
                phases[i + 1].matches[target].matchNumber,
                match.winnerAdvanceMatchNumber,
                reason: reason,
              );
            }
            // As que alimentam o mesmo jogo ficam lado a lado.
            final targets = [
              for (var j = 0; j < phase.matches.length; j++)
                if (phase.advanceIndex[j] case final target?) target,
            ];
            var blocks = targets.isEmpty ? 0 : 1;
            for (var j = 1; j < targets.length; j++) {
              if (targets[j] != targets[j - 1]) blocks++;
            }
            expect(blocks, targets.toSet().length, reason: reason);
          }
        }
        expect(shown, hasLength(plant.length), reason: 'planta $size');
      });
    });

    test('abre na chave e na rodada do jogo do atleta', () {
      final me = {plantTeamId(1)};

      // Venceu a estreia: segue na principal, rodada 2 (#13).
      final unbeaten = _rounds(
        simulatePlant(16, playedThrough: 12).matches,
        teams: me,
      );
      expect(unbeaten.track, winners);
      expect(unbeaten.athleteMatchId, 'm13');
      expect(unbeaten.phases[unbeaten.initialPhaseIndex].key, 'WB:2');
      expect(unbeaten.phases, same(unbeaten.tracks[winners]!.phases));
      expect(unbeaten.trackOfMatch('m13'), winners);
      // A outra chave abre na primeira rodada em aberto dela.
      final other = unbeaten.tracks[losers]!;
      expect(other.phases[other.initialPhaseIndex].key, 'LB:2');
      expect(other.athleteMatchId, 'm13');

      // Perdeu a estreia: repescagem, rodada 1 (#11).
      final dropped = _rounds(
        simulatePlant(16, playedThrough: 8, upsets: {1}).matches,
        teams: me,
      );
      expect(dropped.track, losers);
      expect(dropped.athleteMatchId, 'm11');
      expect(dropped.phases[dropped.initialPhaseIndex].key, 'LB:1');
      expect(dropped.trackOfMatch('m11'), losers);
    });

    test('semifinal e decisão: a chave de onde a partida vem', () {
      final me = {plantTeamId(1)};
      // Final da principal (#27) a jogar.
      final semifinal = _rounds(
        simulatePlant(16, playedThrough: 26).matches,
        teams: me,
      );
      expect(semifinal.track, winners);
      expect(
        semifinal.phases[semifinal.initialPhaseIndex].key,
        BracketRoundsPhase.semifinalsKey,
      );
      expect(semifinal.trackOfMatch('m27'), winners);
      expect(semifinal.trackOfMatch('m28'), losers);
      // Final e 3º lugar não são de nenhuma das duas.
      expect(semifinal.trackOfMatch('m30'), isNull);
      expect(semifinal.trackOfMatch('m29'), isNull);
      expect(semifinal.trackOfMatch('não existe'), isNull);

      // Perdeu a semifinal: disputa o 3º lugar, na página de decisão.
      final third = _rounds(
        simulatePlant(16, playedThrough: 28, upsets: {27}).matches,
        teams: me,
      );
      expect(third.athleteMatchId, 'm29');
      expect(
        third.phases[third.initialPhaseIndex].key,
        BracketRoundsPhase.finalsKey,
      );
    });

    test('sem atleta: a chave de onde há jogo em quadra', () {
      // #9 é da repescagem (rodada 1) e está em quadra; a principal está parada.
      final rounds = _rounds(
        simulatePlant(16, playedThrough: 8, live: {9}).matches,
      );
      expect(rounds.track, losers);
      expect(rounds.phases[rounds.initialPhaseIndex].key, 'LB:1');
      expect(rounds.athleteMatchId, isNull);
    });

    test('só a chave principal gravada: sequência única, com o nome dela', () {
      final rounds = _rounds([
        _m(1, type: 'WB', win: (3, 'A')),
        _m(2, type: 'WB', win: (3, 'B')),
        _m(3, type: 'WB', round: 2, win: (4, 'A')),
        _m(4, type: 'Final'),
      ]);
      expect(rounds.hasTracks, isFalse);
      expect(rounds.track, isNull);
      expect([for (final p in rounds.phases) p.label], [
        'Principal R1',
        'Principal R2',
        'Final',
      ]);
      expect(rounds.trackOfMatch('m1'), isNull);
    });

    test('sem fiação não inventa vencedor da WB caindo na LB', () {
      final rounds = _rounds([
        for (var n = 1; n <= 4; n++) _m(n, type: 'WB'),
        _m(5, type: 'LB'),
        _m(6, type: 'LB'),
      ]);
      expect(rounds.phases.first.advanceIndex, everyElement(isNull));
    });
  });

  group('grupos', () {
    final matches = [
      _m(3, type: 'group', round: 0, pool: 'B', a: 't4', b: 't5'),
      _m(1, type: 'group', round: 0, pool: 'A', a: _me, b: 't2', status: _done, winner: _me),
      _m(2, type: 'group', round: 0, pool: 'A', a: _me, b: 't3'),
      _m(4, type: 'Final'),
    ];

    test('página de grupos vem primeiro, na ordem dos grupos', () {
      final rounds = _rounds(matches, teams: {_me});
      final groups = rounds.phases.first;
      expect(_shortLabels(rounds), ['Grupos', 'Final']);
      expect(groups.key, BracketRoundsPhase.groupsKey);
      expect(groups.label, 'Fase de grupos');
      expect([for (final p in groups.pools) p.poolLabel], [
        'Grupo A',
        'Grupo B',
      ]);
      expect(_numbers(groups), [1, 2, 3]);
      expect(groups.advanceIndex, [null, null, null]);
      expect(groups.status, BracketRoundsPhaseStatus.upcoming);
      expect(rounds.athleteMatchId, 'm2');
      expect(rounds.initialPhaseIndex, 0);
    });

    test('includeGroups: false esconde a página e o atalho dela', () {
      final rounds = _rounds(matches, teams: {_me}, includeGroups: false);
      expect(_shortLabels(rounds), ['Final']);
      expect(rounds.athleteMatchId, isNull);
    });
  });

  group('estado da fase', () {
    test('cancelada não prende a fase em aberto', () {
      final rounds = _rounds([
        _m(1, a: 't1', b: 't2', status: _done, winner: 't1'),
        _m(2, a: 't3', b: 't4', status: TournamentMatchStatus.canceled),
        _m(3, round: 2, type: 'Final'),
      ]);
      expect(rounds.phases.first.status, BracketRoundsPhaseStatus.done);
      expect(rounds.initialPhaseIndex, 1);
    });

    test('bye consumido não prende a fase em aberto', () {
      final rounds = _rounds([
        _m(1, a: 't1', win: (3, 'A')),
        _m(2, a: 't2', b: 't3', status: _done, winner: 't2', win: (3, 'B')),
        _m(3, round: 2, type: 'Final', a: 't1', b: 't2'),
      ]);
      expect(rounds.phases.first.status, BracketRoundsPhaseStatus.done);
      expect(rounds.initialPhaseIndex, 1);
    });
  });
}
