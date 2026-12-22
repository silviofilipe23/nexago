import 'package:nexago_app/features/tournaments/domain/kob/kob_category.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';

import 'kob_fixtures.dart';

/// Os jogos de um grupo de 4 ou de 5, por posição: (lado A, lado B, folga). Os
/// mesmos de `functions/src/doubles-rotation.ts`.
const _rotations = <int, List<(List<int>, List<int>, List<int>)>>{
  4: [
    ([0, 3], [1, 2], []),
    ([0, 1], [2, 3], []),
    ([0, 2], [1, 3], []),
  ],
  5: [
    ([1, 4], [2, 3], [0]),
    ([2, 0], [3, 4], [1]),
    ([3, 1], [4, 0], [2]),
    ([4, 2], [0, 1], [3]),
    ([0, 3], [1, 2], [4]),
  ],
};

/// "s1" é o mais forte. Os pesos são irregulares para as somas não empatarem.
int _strength(String id) => 10000 ~/ int.parse(id.substring(1));

/// Uma fase com os atletas já nas vagas. [played] encerra todos os jogos, com o
/// lado mais forte vencendo pela diferença de força.
List<TournamentMatch> kobStageOf(
  int stage,
  List<KobGroupRoster> groups, {
  bool played = true,
}) {
  return [
    for (final group in groups)
      for (final (index, game) in _rotations[group.teamIds.length]!.indexed)
        () {
          List<String> at(List<int> seats) =>
              [for (final seat in seats) group.teamIds[seat]];
          final (sideA, sideB) = (at(game.$1), at(game.$2));
          final diff = [for (final id in sideA) _strength(id)]
                  .reduce((a, b) => a + b) -
              [for (final id in sideB) _strength(id)].reduce((a, b) => a + b);
          return kobMatch(
            id: 'f$stage-${group.id}-${index + 1}',
            stage: stage,
            groupId: group.id,
            round: index + 1,
            matchNumber: stage * 100 + index,
            sideA: sideA,
            sideB: sideB,
            sitsOut: at(game.$3),
            winner: played ? (diff >= 0 ? 'A' : 'B') : null,
            score: played ? (50000 + diff, 50000) : null,
          );
        }(),
  ];
}

/// Uma fase ainda sem atletas: os jogos de cada grupo só com os rótulos.
List<TournamentMatch> kobVacantStageOf(int stage, List<String> groupIds) => [
      for (final groupId in groupIds)
        for (var round = 1; round <= 3; round++)
          kobVacancy(
            id: 'v$stage-$groupId-$round',
            stage: stage,
            groupId: groupId,
            round: round,
            matchNumber: stage * 100 + round,
            descriptionA: '1º do Grupo A / 2º do Grupo B',
            descriptionB: '1º melhor 3º / 2º melhor 3º',
          ),
    ];

KobGroupRoster kobRoster(String id, List<int> athletes) =>
    KobGroupRoster(id: id, teamIds: [for (final n in athletes) 's$n']);

/// Torneio de 25: 5 grupos de 5, 10 em 2 grupos de 5, 4 num grupo só e a final.
const kobConfigOf25 = KobConfig(
  groupCount: 5,
  groupSize: 5,
  qualifiers: 10,
  stages: [
    KobStagePlan(groupCount: 2, qualifiers: 4),
    KobStagePlan(groupCount: 1, qualifiers: 2),
  ],
);

final kobFirstGroupsOf25 = [
  kobRoster('A', [1, 10, 11, 20, 21]),
  kobRoster('B', [2, 9, 12, 19, 22]),
  kobRoster('C', [3, 8, 13, 18, 23]),
  kobRoster('D', [4, 7, 14, 17, 24]),
  kobRoster('E', [5, 6, 15, 16, 25]),
];

final kobSecondGroupsOf25 = [
  kobRoster('A', [1, 3, 5, 7, 9]),
  kobRoster('B', [2, 4, 6, 8, 10]),
];

final kobThirdGroupOf25 = kobRoster('3', [1, 2, 3, 4]);

KobStageSnapshot kobSnapshotOf(List<KobGroupRoster> groups) => KobStageSnapshot(
      qualified: [for (final group in groups) ...group.teamIds],
      groups: groups,
    );
