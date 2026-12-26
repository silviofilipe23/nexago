import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/team_profile/team_profile_insights.dart';
import 'package:nexago_app/features/tournaments/domain/team_profile/team_public_profile_logic.dart';
import 'package:nexago_app/features/tournaments/domain/team_profile/team_public_profile_models.dart';

import 'team_profile_test_support.dart';

TeamCampaignEntry _campaign(String result, [DateTime? playedAt]) =>
    TeamCampaignEntry(
      tournamentId: '$result-$playedAt',
      tournamentName: 'Torneio',
      resultLabel: result,
      wins: 1,
      losses: 1,
      playedAt: playedAt,
    );

TeamHeadToHeadEntry _versus(int wins, int losses) => TeamHeadToHeadEntry(
  opponentTeamId: '$wins-$losses',
  opponentLabel: 'Equipe',
  wins: wins,
  losses: losses,
);

void main() {
  setUpAll(setUpTeamProfileTests);

  final day = DateTime(2026, 12, 13);

  group('textos do perfil', () {
    test('capa: nível e cidade; elenco: quantidade, idade e gênero', () {
      expect(
        teamProfileStageTags(duoProfile()),
        startsWith('Avançado · Brasília'),
      );
      expect(teamProfileRosterSummary(duoProfile()), '2 · Adulto · Masculino');
      expect(teamProfileRosterSummary(squadProfile()), '4 · Adulto · Misto');
    });

    test('o que falta no perfil some, sem separador sobrando', () {
      final team = testTeam(
        athletes: [
          testAthlete('a', 'Ana', category: null, gender: null, age: null),
          testAthlete('b', 'Bia', category: null, gender: null, age: null),
        ],
      );
      expect(teamProfileStageTags(team), isNot(startsWith(' ·')));
      expect(teamProfileRosterSummary(team), '2');
    });

    test('mês da formação sai sem o ponto do intl', () {
      expect(formatTeamFormedLabel(DateTime(2025, 3, 10)), 'mar/2025');
    });
  });

  group('buildTeamRecentForm', () {
    test('os cinco últimos, do mais recente, com o total do histórico', () {
      final form = buildTeamRecentForm(
        teamId: testTeamId,
        matches: [
          for (final (i, won) in [
            false, true, false, true, true, true, //
          ].indexed)
            testMatch(won: won, day: day, hour: 8 + i),
        ],
      );
      expect(form.lastResults, [true, true, true, false, true]);
      expect(form.streakLabel, '3 vitórias seguidas');
      expect(form.totalLabel, '4V · 2D no total');
    });

    test('sequência de derrotas e de um jogo só', () {
      TeamRecentForm of(List<bool> latestFirst) => buildTeamRecentForm(
        teamId: testTeamId,
        matches: [
          for (final (i, won) in latestFirst.indexed)
            testMatch(won: won, day: day, hour: 20 - i),
        ],
      );
      expect(of([false, false, true]).streakLabel, '2 derrotas seguidas');
      expect(of([false, true]).streakLabel, 'Vem de derrota');
      expect(of([true]).streakLabel, 'Vem de vitória');
    });

    test('sem jogos fica vazio', () {
      final form = buildTeamRecentForm(teamId: testTeamId, matches: const []);
      expect(form.isEmpty, isTrue);
      expect(form.isWinning, isFalse);
      expect(form.streakLabel, isEmpty);
    });
  });

  group('resultado da campanha', () {
    test('cada sigla vira a fase, e o que não é mata-mata, as primeiras', () {
      expect(teamCampaignStage('1º'), TeamCampaignStage.champion);
      expect(teamCampaignStage('F'), TeamCampaignStage.finalist);
      expect(teamCampaignStage('Disputa 3º lugar'), TeamCampaignStage.semi);
      expect(teamCampaignStage('QF'), TeamCampaignStage.quarter);
      expect(teamCampaignStage('Fase de Grupos'), TeamCampaignStage.early);
    });

    test('rótulo longo cabe na coluna', () {
      expect(teamCampaignShortLabel('Disputa 3º lugar'), 'SF');
      expect(teamCampaignShortLabel('Fase de Grupos'), 'GR');
      expect(teamCampaignShortLabel('Rodada 2'), 'R2');
      expect(teamCampaignShortLabel('Partida'), 'PAR');
      expect(teamCampaignShortLabel('O16'), 'O16');
    });
  });

  test('campanhas por ano, sem data no fim', () {
    final years = groupTeamCampaignsByYear([
      _campaign('1º', DateTime.utc(2026, 12, 13)),
      _campaign('F', DateTime.utc(2026, 4, 12)),
      _campaign('SF', DateTime.utc(2025, 5, 18)),
      _campaign('QF'),
    ]);
    expect(years.map((y) => y.title), ['2026', '2025', 'Sem data']);
    expect(years.map((y) => y.countLabel), [
      '2 torneios',
      '1 torneio',
      '1 torneio',
    ]);
  });

  group('buildTeamReachPoints', () {
    test('do mais antigo ao mais novo, com o ano só quando muda', () {
      final points = buildTeamReachPoints([
        _campaign('1º', DateTime.utc(2026, 12, 13)),
        _campaign('QF', DateTime.utc(2026, 6, 14)),
        _campaign('O16', DateTime.utc(2025, 5, 18)),
      ]);
      expect(points.map((p) => p.monthLabel), ['mai 25', 'jun 26', 'dez']);
      expect(points.map((p) => p.height), [0, 0.25, 1]);
    });

    test('chão desce quando a equipe parou antes das oitavas', () {
      final points = buildTeamReachPoints([
        _campaign('O16', DateTime.utc(2026, 6)),
        _campaign('Fase de Grupos', DateTime.utc(2026, 5)),
      ]);
      expect(points.first.height, 0);
      expect(points.last.height, greaterThan(0));
    });

    test('só vale rótulo embaixo do ponto que é um vale', () {
      final points = buildTeamReachPoints([
        _campaign('1º', DateTime.utc(2026, 4)),
        _campaign('QF', DateTime.utc(2026, 3)),
        _campaign('F', DateTime.utc(2026, 2)),
        _campaign('O16', DateTime.utc(2026, 1, 15)),
      ]);
      expect(points.map((p) => p.isDip), [true, false, true, false]);
    });

    test('fica com os mais recentes e ignora quem não tem data', () {
      final points = buildTeamReachPoints([
        for (var month = 12; month > 2; month--)
          _campaign('SF', DateTime.utc(2026, month, 10)),
        _campaign('1º'),
      ]);
      expect(points, hasLength(8));
      expect(points.first.monthLabel, 'mai 26');
      expect(points.last.monthLabel, 'dez');
      expect(buildTeamReachPoints([_campaign('1º')]), isEmpty);
    });
  });

  test('saldo contra adversários', () {
    final balance = buildTeamHeadToHeadBalance([
      _versus(3, 1),
      _versus(2, 0),
      _versus(1, 1),
      _versus(0, 1),
    ]);
    expect(balance.ahead, 2);
    expect(balance.tied, 1);
    expect(balance.behind, 1);
    expect(balance.opponents, 4);
  });

  group('TeamProfileHistoryView', () {
    test('sem histórico só os pontos do ranking são conhecidos', () {
      final loading = TeamProfileHistoryView.pending(rankingPoints: 1840);
      expect(loading.isLoading, isTrue);
      expect(loading.stats.points, 1840);
      final failed = TeamProfileHistoryView.pending(
        rankingPoints: 0,
        failed: true,
      );
      expect(failed.isLoading, isFalse);
      expect(failed.isReady, isFalse);
    });

    test('com histórico, tudo calculado', () {
      final view = TeamProfileHistoryView.from(
        history: duoHistory(),
        teamId: testTeamId,
        rankingPoints: 1840,
      );
      expect(view.isReady, isTrue);
      expect(view.stats.games, 34);
      expect(view.stats.winRatePercent, 74);
      expect(view.stats.titles, 3);
      expect(view.campaigns.map((c) => c.resultLabel), [
        '1º', 'F', 'SF', '1º', 'QF', '1º', 'O16', //
      ]);
      expect(view.headToHead, hasLength(6));
      expect(view.form.totalLabel, '25V · 9D no total');
    });
  });
}
