import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/kob/kob_standings.dart';

/// Os mesmos casos que rodam no servidor (`functions`) e no portal
/// (`frontend/shared/king-of-beach`). A tabela do app não pode discordar da que
/// decide quem passa.
const _casesPath = '../frontend/shared/king-of-beach/kob-cases.json';

List<String> _strings(dynamic raw) => [for (final item in raw as List) '$item'];

KobRow _row(Map<String, dynamic> raw) => KobRow(
      teamId: raw['teamId'] as String,
      played: raw['played'] as int,
      wins: raw['wins'] as int,
      losses: raw['losses'] as int,
      points: raw['points'] as int,
      scored: raw['scored'] as int,
      conceded: raw['conceded'] as int,
    );

Map<String, dynamic> _rowJson(KobRow row) => {
      'teamId': row.teamId,
      'played': row.played,
      'wins': row.wins,
      'losses': row.losses,
      'points': row.points,
      'scored': row.scored,
      'conceded': row.conceded,
      'balance': row.balance,
    };

void main() {
  final cases =
      jsonDecode(File(_casesPath).readAsStringSync()) as Map<String, dynamic>;

  group('tabela do grupo (kob-cases.json › standings)', () {
    for (final raw in cases['standings'] as List) {
      final c = raw as Map<String, dynamic>;
      test(c['name'] as String, () {
        final games = [
          for (final g in c['games'] as List)
            KobGame(
              sideA: _strings(g['sideA']),
              sideB: _strings(g['sideB']),
              winner: g['winner'] as String?,
              pointsA: g['pointsA'] as int,
              pointsB: g['pointsB'] as int,
            ),
        ];

        final rows = tallyKobGroup(
          _strings(c['athleteIds']),
          games,
          c['pointsPerWin'] as int,
        );

        expect(rows.map(_rowJson).toList(), c['expectedRows']);
        expect(
          rankKobGroup(rows, _strings(c['seedOrder'])),
          _strings(c['expectedOrder']),
        );
      });
    }
  });

  group('ordem e empates (kob-cases.json › ranking)', () {
    for (final raw in cases['ranking'] as List) {
      final c = raw as Map<String, dynamic>;
      test(c['name'] as String, () {
        final rows = [
          for (final r in c['rows'] as List) _row(r as Map<String, dynamic>),
        ];

        expect(
          rankKobGroup(rows, _strings(c['seedOrder'])),
          _strings(c['expectedOrder']),
        );
        expect(kobTiedClusters(rows), [
          for (final tie in c['expectedTies'] as List) _strings(tie),
        ]);
      });
    }
  });

  group('corte (kob-cases.json › qualifiers)', () {
    for (final raw in cases['qualifiers'] as List) {
      final c = raw as Map<String, dynamic>;
      test(c['name'] as String, () {
        final groups = [
          for (final g in c['groups'] as List)
            KobGroupTable(
              groupId: g['groupId'] as String,
              order: _strings(g['order']),
              rows: [
                for (final r in g['rows'] as List)
                  _row(r as Map<String, dynamic>),
              ],
            ),
        ];

        final cut = kobQualifiers(groups, c['count'] as int);

        expect(cut.qualified, _strings(c['expectedQualified']));
        expect(cut.cutTies, [
          for (final tie in c['expectedCutTies'] as List) _strings(tie),
        ]);
      });
    }
  });
}
