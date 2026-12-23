import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/tournaments/domain/discovery_spotlight_models.dart';
import 'package:nexago_app/features/tournaments/domain/league_ranking_models.dart';
import 'package:nexago_app/features/tournaments/domain/league_season/league_season_view.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';

import 'league_season_logic_fixtures.dart';

LeagueSeasonBoard _teamsOf(LeagueSeasonView view) =>
    view.categories.first.teams;

LeagueSeasonRow _row(LeagueSeasonView view, String id) =>
    _teamsOf(view).rows.firstWhere((row) => row.id == id);

const _counted = LeagueSeasonResultKind.counted;
const _discarded = LeagueSeasonResultKind.discarded;
const _missed = LeagueSeasonResultKind.missed;
const _pending = LeagueSeasonResultKind.pending;

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  group('categoria de quem olha', () {
    test('a que ele disputa vem primeiro', () {
      final view = seasonView(viewerGender: 'Masculino');
      expect(view.viewerCategoryId, fiCategoryId);
      expect(view.categories.map((c) => c.id), ['fi', 'mo', 'mx']);
      expect(view.categories.map((c) => c.isViewerCategory), [
        true,
        false,
        false,
      ]);
      expect(view.categoryById('mx')!.name, 'Misto');
      expect(view.categoryById('nada'), isNull);
    });

    test('disputando mais de uma, a de mais pontos', () {
      final view = seasonView(
        viewerTeamIds: {biaTeamId, 'mista'},
        teams: [
          ...fiEntries(),
          teamEntry('mista', [
            stageResult(1, 1),
            stageResult(2, 1),
          ], categoryId: 'mx'),
        ],
      );
      expect(view.viewerCategoryId, 'mx');
      expect(view.categories[1].id, 'mo');
      expect(
        view.categoryById('fi')!.teams.rows.where((r) => r.isViewer).single.id,
        biaTeamId,
      );
    });

    test('quem nunca jogou: a do gênero do perfil', () {
      expect(visitorView(gender: 'Feminino').viewerCategoryId, 'fi');
      expect(visitorView(gender: 'Masculino').viewerCategoryId, 'mo');
    });

    test('sem gênero no perfil: a primeira com ranking, sem dizer que é a '
        'dele', () {
      final view = visitorView(gender: null);
      expect(view.viewerCategoryId, 'fi');
      expect(view.categories.any((c) => c.isViewerCategory), isFalse);
    });

    test('ninguém pontuou em nenhuma: a primeira da liga', () {
      expect(visitorView(gender: null, teams: []).viewerCategoryId, 'mo');
    });
  });

  group('ranking por dupla', () {
    test('ordem, corte e nota de andamento', () {
      final view = seasonView();
      final board = _teamsOf(view);

      expect(board.rows, hasLength(14));
      expect(board.rows.first.id, marinaTeamId);
      expect(board.rows.first.rankLabel, '1º');
      expect(board.rows.first.pointsLabel, '1.900');
      expect(board.cutAfterIndex, 7);
      expect(board.cutLabel, 'Até aqui, Grande Final');
      expect(board.rows.indexWhere((r) => r.isOutsideCut), 8);
      expect(board.rows.where((r) => r.isOutsideCut), hasLength(6));
      expect(view.categories.first.progressNote, 'Após 5 de 6 etapas.');
      expect(view.categories.first.barsNote, 'Barra vazada: descartada.');
      expect(view.categories.first.teamsLabel, 'Duplas');
    });

    test('empate em pontos desempata pelo id', () {
      final view = visitorView(
        teams: [
          teamEntry('b', [stageResult(1, 1)]),
          teamEntry('a', [stageResult(2, 1)]),
        ],
      );
      expect(_teamsOf(view).rows.map((r) => r.id), ['a', 'b']);
    });

    test('a linha de quem olha', () {
      final row = _row(seasonView(), biaTeamId);

      expect(row.isViewer, isTrue);
      expect(row.nameLines, ['Bia Rezende (você)', 'Lara Couto']);
      expect(row.semanticLabel, '9º, Bia Rezende e Lara Couto, ${pts('560')}');
      expect(row.profileKind, LeagueSeasonProfileKind.team);
      expect(row.profileLabel, 'Perfil da dupla');
    });

    test('"(você)" vai no nome certo quando quem olha é o segundo', () {
      final row = _row(seasonView(viewerUid: 'fi-09-b'), biaTeamId);
      expect(row.nameLines, ['Bia Rezende', 'Lara Couto (você)']);
    });

    test('sem Grande Final, ou com menos linhas que vagas, não há corte', () {
      final board = _teamsOf(seasonView(league: leagueOf(grandFinal: false)));
      expect(board.cutAfterIndex, isNull);
      expect(board.rows.any((r) => r.isOutsideCut), isFalse);
      expect(
        _teamsOf(seasonView(league: leagueOf(spots: 20))).cutAfterIndex,
        isNull,
      );
    });

    test('barras: conta, descarta, sem pontos e ainda por jogar', () {
      final view = seasonView();
      final leader = _row(view, marinaTeamId).bars;
      expect(leader.map((b) => b.kind), [
        _counted,
        _counted,
        _counted,
        _discarded,
        _counted,
        _pending,
      ]);
      expect(leader.map((b) => b.fraction), [1, 0.8, 1, 0.64, 1, 0]);
      expect(_row(view, biaTeamId).bars[1].kind, _missed);
    });

    test('empate de pontos: a etapa mais antiga conta', () {
      // Cris e Mel: 120, 200, 200, 200, 120.
      expect(_row(seasonView(), 'fi-07').bars.map((b) => b.kind), [
        _counted,
        _counted,
        _counted,
        _counted,
        _discarded,
        _pending,
      ]);
    });

    test('campanha', () {
      final view = seasonView();
      final cells = _row(view, marinaTeamId).campaign;
      expect(cells.map((c) => c.placeLabel), [
        '1º',
        '2º',
        '1º',
        '3º',
        '1º',
        '–',
      ]);
      expect(cells.last.pointsLabel, 'aberta');
      expect(cells.last.pageIndex, 5);
      expect(
        cells.last.semanticLabel,
        'Etapa 6: inscrições abertas. Ir para a etapa',
      );
      expect(cells[3].caption, 'nov');
      expect(
        cells[3].semanticLabel,
        'Etapa 4: 3º, ${pts('320')}, descartado. Ir para a etapa',
      );

      final missed = _row(view, biaTeamId).campaign[1];
      expect(missed.pointsLabel, 'sem pts');
      expect(missed.placeLabel, '–');
      expect(missed.semanticLabel, 'Etapa 2: sem pontos. Ir para a etapa');
    });

    test('campanha de etapa ainda sem inscrição', () {
      final view = seasonView(
        tournaments: seasonTournaments(
          stage6: finalStageTournament(
            status: TournamentListingStatus.scheduled,
          ),
        ),
      );
      expect(_row(view, biaTeamId).campaign.last.pointsLabel, 'em breve');
    });

    test('campanha de etapa em quadra', () {
      final view = seasonView(
        tournaments: seasonTournaments(
          stage6: finalStageTournament(status: TournamentListingStatus.live),
        ),
      );
      expect(_row(view, biaTeamId).campaign.last.pointsLabel, 'ao vivo');
    });

    test('resumo', () {
      final view = seasonView();
      expect(
        _row(view, marinaTeamId).summary,
        'Fez ${pts('2.220')}. Descartou 320 da Etapa 4.',
      );
      expect(
        _row(view, 'fi-02').summary,
        'Fez ${pts('2.120')}. Descartou 320 da Etapa 3. '
        '${pts('100')} atrás do 1º.',
      );
      expect(
        _row(view, biaTeamId).summary,
        'Os 4 resultados contam. '
        '${pts('80')} atrás da zona da Grande Final.',
      );
    });

    test('a soma não fecha com o servidor: só o total', () {
      final view = seasonView(
        teams: [
          teamEntry(biaTeamId, [
            for (var n = 1; n <= 5; n++) stageResult(n, 1),
          ], total: 999),
        ],
      );
      final row = _row(view, biaTeamId);

      expect(row.pointsLabel, '999');
      expect(row.bars.take(5).map((b) => b.kind), everyElement(_counted));
      expect(row.campaign.take(5).map((c) => c.kind), everyElement(_counted));
      expect(
        row.campaign[4].semanticLabel,
        'Etapa 5: 1º, ${pts('500')}. Ir para a etapa',
      );
      expect(row.summary, 'Fez ${pts('999')}.');
      expect(view.rules.exampleSum, 'Você: ${pts('999')}');
      expect(
        view.rules.exampleBars.take(5).map((b) => b.kind),
        everyElement(_counted),
      );
    });

    test('resumo nos empates e com um resultado só', () {
      final view = visitorView(
        league: leagueOf(spots: 2),
        teams: [
          teamEntry('a', [stageResult(1, 1)]),
          teamEntry('b', [stageResult(1, 1)]),
          teamEntry('c', [stageResult(1, 1)]),
        ],
      );
      expect(
        _row(view, 'b').summary,
        'O único resultado conta. Empate em pontos com o 1º.',
      );
      expect(
        _row(view, 'c').summary,
        'O único resultado conta. '
        'Empate em pontos com a última vaga da Grande Final.',
      );
    });

    test('nome próprio numa linha; sem nome, a unidade', () {
      final view = visitorView(
        teams: [
          teamEntry('a', [stageResult(1, 1)]),
          teamEntry('b', [stageResult(1, 2)]),
          teamEntry('c', [stageResult(1, 3)]),
          teamEntry('d', [stageResult(1, 4)]),
        ],
      );
      expect(_row(view, 'a').nameLines, ['Dupla']);

      final named = seasonView(
        teams: [
          for (final id in ['a', 'b', 'c']) teamEntry(id, [stageResult(1, 1)]),
        ],
        teamNames: {
          'a': 'Sacadas do Cerrado',
          'b': 'Ana Sá e Bê Luz',
          'c': 'c',
        },
      );
      expect(_row(named, 'a').nameLines, ['Sacadas do Cerrado']);
      expect(_row(named, 'b').nameLines, ['Ana Sá', 'Bê Luz']);
      // O serviço devolve o próprio id quando não acha a equipe.
      expect(_row(named, 'c').nameLines, ['Dupla']);
    });

    test('categoria de equipe', () {
      final view = seasonView(
        tournaments: {
          't1': tournamentOf(
            't1',
            offers: [offerOf(fiCategoryId, teamSize: 4)],
          ),
        },
        teamNames: {biaTeamId: 'Areia e Sal'},
        teams: [
          teamEntry(biaTeamId, [stageResult(1, 1)]),
        ],
      );
      expect(view.categories.first.teamsLabel, 'Equipes');
      final row = _row(view, biaTeamId);
      expect(row.nameLines, ['Areia e Sal (você)']);
      expect(row.profileLabel, 'Perfil da equipe');
      expect(
        (view.pages.first as LeagueStageFinishedPage).scoredLabel,
        '1 equipe pontuou',
      );
      expect(view.rules.finalBody, 'Em março, 8 equipes de cada categoria.');
    });

    test('categoria individual fala no atleta', () {
      final view = seasonView(
        tournaments: {
          't1': tournamentOf(
            't1',
            offers: [offerOf(fiCategoryId, teamSize: 1)],
          ),
        },
        teamNames: {biaTeamId: 'Bia Rezende'},
        teams: [
          teamEntry(biaTeamId, [stageResult(1, 1)]),
        ],
      );
      expect(view.categories.first.teamsLabel, 'Individual');
      expect(_row(view, biaTeamId).profileLabel, 'Perfil de Bia');
      expect(view.rules.finalTitle, 'Os 8 primeiros vão à Grande Final');
      final page = view.pages.last as LeagueFinalPage;
      expect(page.standing!.title, 'Você, ${pts('500')}');
    });

    test('vazio', () {
      final board = _teamsOf(visitorView(teams: []));
      expect(board.rows, isEmpty);
      expect(
        board.emptyMessage,
        'Ninguém pontuou nesta categoria ainda. O ranking aparece depois da '
        'primeira etapa jogada.',
      );
    });
  });

  group('ranking por atleta', () {
    test('sem corte, com o próprio nome e o que entrou na soma', () {
      final board = seasonView().categories.first.athletes;

      expect(board.rows, hasLength(28));
      expect(board.cutAfterIndex, isNull);
      expect(board.rows.any((r) => r.isOutsideCut), isFalse);
      expect(board.rows.first.nameLines, ['Marina Prado']);
      expect(
        board.rows.first.summary,
        'Fez ${pts('2.220')}. Descartou 320 da Etapa 4.',
      );
      expect(board.rows.first.profileLabel, 'Perfil de Marina');
      expect(board.rows.first.profileKind, LeagueSeasonProfileKind.athlete);
      final me = board.rows.singleWhere((r) => r.isViewer);
      expect(me.id, 'fi-09-a');
      expect(me.nameLines, ['Bia Rezende (você)']);
      expect(me.bars, hasLength(6));
      expect(me.semanticLabel, '${me.rankLabel}, Bia Rezende, ${pts('560')}');
    });

    test('uma etapa e sem nome', () {
      final row = seasonView(
        athletes: [
          athleteEntry('x', [stageResult(1, 1)]),
        ],
      ).categories.first.athletes.rows.single;
      expect(row.nameLines, ['Atleta']);
      expect(row.summary, 'O único resultado conta.');
      expect(row.profileLabel, 'Perfil do atleta');
    });
  });

  group('como pontua', () {
    test('4 melhores de 6, com o caso de quem olha', () {
      final rules = seasonView().rules;

      expect(rules.title, 'Valem os 4 melhores de 6');
      expect(
        rules.body,
        'Cada etapa dá pontos pela colocação da dupla. A partir do 5º '
        'resultado, o pior sai da conta.',
      );
      expect(rules.exampleSum, 'Você: 120 + 200 + 120 + 120 = ${pts('560')}');
      expect(rules.exampleBars.map((b) => b.pointsLabel), [
        '120',
        'sem pts',
        '200',
        '120',
        '120',
        '?',
      ]);
      expect(rules.exampleBars[2].fraction, 1);
      expect(rules.exampleBars[0].fraction, 0.6);
      expect(rules.exampleBars[0].caption, 'ago');
      expect(rules.finalTitle, 'As 8 primeiras vão à Grande Final');
      expect(rules.finalBody, 'Em março, 8 duplas de cada categoria.');
      expect(rules.finalSpots, 8);
      expect(rules.regulation, 'Circuito de vôlei de praia em duplas.');
      expect(rules.organizerName, 'Areia Viva Eventos');
      expect(rules.organizerId, 'org-1');
      expect(rules.organizerCaption, 'Organiza a liga · Goiânia, GO');
    });

    test('3 melhores de 5, com o caso de quem lidera', () {
      const mode = LeaguePointsCountingMode.best3Of5;
      final rules = visitorView(
        league: leagueOf(
          mode: mode,
          stages: [for (var n = 1; n <= 5; n++) stageOf(n)],
          planned: 5,
          grandFinal: false,
          city: null,
          state: null,
          description: ' ',
        ),
        teams: fiEntries(mode: mode),
      ).rules;

      expect(rules.title, 'Valem os 3 melhores de 5');
      expect(rules.body, contains('A partir do 4º resultado'));
      expect(
        rules.exampleSum,
        'Marina e Jú, 1º no Feminino Intermediário: '
        '500 + 500 + 500 = ${pts('1.500')}',
      );
      expect(rules.finalTitle, isNull);
      expect(rules.finalBody, isNull);
      expect(rules.finalSpots, 0);
      expect(rules.regulation, isNull);
      expect(rules.organizerCaption, 'Organiza a liga');
    });

    test('todas contam', () {
      const mode = LeaguePointsCountingMode.allStages;
      final rules = seasonView(
        league: leagueOf(mode: mode, spots: 1, hasSeasonEnd: false),
        teams: fiEntries(mode: mode),
      ).rules;

      final view = seasonView(
        league: leagueOf(mode: mode, spots: 1, hasSeasonEnd: false),
        teams: fiEntries(mode: mode),
      );
      expect(view.categories.first.barsNote, isNull);
      expect(rules.title, 'Todas as etapas contam');
      expect(
        rules.body,
        'Cada etapa dá pontos pela colocação da dupla. Todos os resultados '
        'entram na soma.',
      );
      expect(rules.finalTitle, 'A primeira vai à Grande Final');
      expect(rules.finalBody, '1 dupla de cada categoria.');
    });

    test('liga com menos etapas que os N melhores: todas contam', () {
      final rules = visitorView(
        league: leagueOf(stages: [stageOf(1), stageOf(2)], planned: 2),
      ).rules;
      expect(rules.title, 'Todas as etapas contam');
    });

    test('a conta não fecha com o servidor: mostra só o total', () {
      final rules = seasonView(
        teams: [
          teamEntry(biaTeamId, [stageResult(1, 1)], total: 480),
        ],
      ).rules;
      expect(rules.exampleSum, 'Você: ${pts('480')}');
    });

    test('ninguém no ranking: sem exemplo', () {
      final rules = visitorView(teams: []).rules;
      expect(rules.exampleBars, isEmpty);
      expect(rules.exampleSum, isNull);
    });
  });

  group('faixa', () {
    test('fora e dentro da zona', () {
      final strip = seasonView().strip;
      expect(strip.rankLabel, '9º');
      expect(strip.eyebrow, 'Ranking · Feminino Intermediário');
      expect(strip.title, 'Você, ${pts('560')}');
      expect(strip.status, 'fora da final');
      expect(strip.statusTone, SpotlightTone.pending);
      expect(
        strip.semanticLabel,
        'Abrir o ranking Feminino Intermediário. '
        'Você está em 9º, com ${pts('560')}',
      );

      final inside = seasonView(viewerTeamIds: {marinaTeamId}).strip;
      expect(inside.status, 'na zona da final');
      expect(inside.statusTone, SpotlightTone.win);
    });

    test('sem Grande Final não há situação', () {
      expect(
        seasonView(league: leagueOf(grandFinal: false)).strip.status,
        isNull,
      );
    });

    test('visitante vê quem lidera; vazia; sem categoria', () {
      final strip = visitorView().strip;
      expect(strip.title, 'Marina e Jú, ${pts('1.900')}');
      expect(strip.status, isNull);
      expect(
        strip.semanticLabel,
        'Abrir o ranking Feminino Intermediário. '
        'Líder: Marina Prado e Jú Sampaio, 1º, com ${pts('1.900')}',
      );

      final empty = visitorView(teams: []).strip;
      expect(empty.rankLabel, '');
      expect(empty.title, 'Ninguém pontuou ainda');

      final none = visitorView(league: leagueOf(categories: [])).strip;
      expect(none.eyebrow, 'Ranking');
      expect(none.semanticLabel, 'Abrir o ranking');
    });
  });

  group('cabeçalho', () {
    test('título, temporada, cidade, compartilhar', () {
      final view = seasonView();
      expect(view.leagueId, 'l');
      expect(view.title, 'Circuito Areia Viva');
      expect(view.subtitle, 'Temporada 2026/27 · Goiânia, GO');
      expect(view.shareText, 'Confira a liga Circuito Areia Viva no NexaGO!');
      expect(view.notice, isNull);
    });

    test('omite o que falta', () {
      String subtitle(DiscoveryLeague league) =>
          seasonView(league: league).subtitle;

      expect(
        subtitle(leagueOf(seasonLabel: null, seasonStart: DateTime(2026, 8))),
        'Ago – Mar 2027 · Goiânia, GO',
      );
      expect(subtitle(leagueOf(seasonLabel: null, state: null)), 'Goiânia');
      expect(
        subtitle(leagueOf(seasonLabel: null, city: null, state: null)),
        '',
      );
    });

    test('aviso de liga encerrada', () {
      expect(
        seasonView(league: leagueOf(listingStatus: 'ended')).notice,
        'Circuito encerrado.',
      );
    });

    test('nenhuma etapa jogada', () {
      final view = visitorView(
        league: leagueOf(stages: [], planned: null),
        teams: [],
      );
      expect(view.categories.first.progressNote, 'Nenhuma etapa publicada.');
    });
  });
}
