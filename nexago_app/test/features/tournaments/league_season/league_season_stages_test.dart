import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/tournaments/domain/discovery_spotlight_models.dart';
import 'package:nexago_app/features/tournaments/domain/league_ranking_models.dart';
import 'package:nexago_app/features/tournaments/domain/league_season/league_season_view.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';

import 'league_season_logic_fixtures.dart';

LeagueStageOpenPage _openPage(LeagueSeasonView view, [int index = 5]) =>
    view.pages[index] as LeagueStageOpenPage;

LeagueStageFinishedPage _donePage(LeagueSeasonView view, int index) =>
    view.pages[index] as LeagueStageFinishedPage;

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  group('páginas da temporada', () {
    test('uma por etapa e a Grande Final no fim', () {
      final view = seasonView();

      expect(view.pages, hasLength(7));
      expect(view.pages.take(5), everyElement(isA<LeagueStageFinishedPage>()));
      expect(view.pages[5], isA<LeagueStageOpenPage>());
      expect(view.pages[6], isA<LeagueFinalPage>());
      expect(view.marks, hasLength(7));
    });

    test('etapas previstas além das criadas viram páginas "Etapa N"', () {
      final view = seasonView(
        league: leagueOf(stages: [for (var n = 1; n <= 4; n++) stageOf(n)]),
      );

      final planned = view.pages.whereType<LeagueStagePlannedPage>().toList();
      // Das 6 planejadas, uma é a Grande Final.
      expect(planned.map((p) => p.stageLabel), ['Etapa 5']);
      expect(planned.first.title, 'Etapa 5');
      expect(planned.first.statusLabel, 'Em breve');
      expect(planned.first.dateLine, isNull);
      expect(view.marks[4].caption, 'E5');
      expect(view.marks[4].label, 'E5');
    });

    test('etapa sem torneio no catálogo é prevista, com nome e mês', () {
      final view = seasonView(
        league: leagueOf(
          stages: [
            stageOf(1),
            stageOf(
              2,
              name: 'Etapa Cerrado',
              tournamentIds: ['sumiu'],
              startAt: DateTime(2027, 1, 16),
            ),
            stageOf(3, tournamentIds: [], dateLabel: 'Fim de fevereiro'),
          ],
          planned: 3,
        ),
        teams: [
          teamEntry(biaTeamId, [stageResult(1, 9)]),
        ],
        athletes: const [],
      );

      final second = view.pages[1] as LeagueStagePlannedPage;
      expect(second.title, 'Etapa Cerrado');
      expect(second.stageLabel, 'Etapa 2');
      expect(second.dateLine, 'Janeiro de 2027');
      expect(
        second.message,
        'O torneio desta etapa ainda não foi publicado. '
        'Ele aparece aqui quando as inscrições abrirem.',
      );
      expect(second.standing, isNotNull);
      expect(
        (view.pages[2] as LeagueStagePlannedPage).dateLine,
        'Fim de fevereiro',
      );
    });

    test('liga sem etapa tem uma página só, sem afirmar circuito', () {
      final view = visitorView(
        league: leagueOf(stages: [], planned: null, grandFinal: false),
        teams: [],
      );

      final page = view.pages.single as LeagueStagePlannedPage;
      expect(page.message, 'As etapas desta liga ainda não foram publicadas.');
      expect(page.standing, isNull);
      expect(view.marks, hasLength(1));
      expect(view.initialPageIndex, 0);
    });

    test(
      'etapa feita sem torneio no catálogo é encerrada, sem o que abrir',
      () {
        final view = seasonView(
          league: leagueOf(
            stages: [
              stageOf(
                1,
                name: 'Abertura',
                tournamentIds: ['fora'],
                state: LeagueStageState.done,
                startAt: DateTime(2026, 8, 15),
                endAt: DateTime(2026, 8, 16),
              ),
              stageOf(
                2,
                tournamentIds: [],
                state: LeagueStageState.done,
                dateLabel: 'Setembro',
              ),
            ],
            planned: 2,
          ),
        );

        final page = _donePage(view, 0);
        expect(page.tournamentId, '');
        expect(page.statusLabel, 'Encerrada');
        expect(page.podium, isEmpty);
        expect(page.tournamentName, 'Abertura');
        expect(page.dateLine, '15 e 16 ago 2026, sáb e dom');
        expect(page.placeLine, '');
        // Sem casar pelo torneio, vale a ordem da etapa.
        expect(page.viewerResult!.placeLabel, '9º');
        expect(_donePage(view, 1).dateLine, 'Setembro');
        expect(_donePage(view, 1).dateTitle, '');
        expect(_donePage(view, 1).tournamentId, '');
        // Etapa sem nome próprio não repete "Etapa 2" abaixo do cabeçalho.
        expect(_donePage(view, 1).tournamentName, '');
      },
    );
  });

  group('Grande Final gravada como etapa', () {
    List<DiscoveryLeagueStage> stagesWithFinal(int regular) => [
      for (var n = 1; n <= regular; n++) stageOf(n),
      grandFinalStage(order: regular + 1),
    ];

    void expectSeason(LeagueSeasonView view, {required int stages}) {
      expect(view.pages, hasLength(stages + 1));
      expect(view.pages.whereType<LeagueFinalPage>(), hasLength(1));
      expect(view.pages.last, isA<LeagueFinalPage>());
      expect(view.marks, hasLength(stages + 1));
      expect(view.categories.first.progressNote, 'Após 5 de $stages etapas.');
      expect(view.categories.first.teams.rows.first.bars, hasLength(stages));
    }

    test('app do organizador: 6 etapas + a final, planejadas 6', () {
      final view = seasonView(league: leagueOf(stages: stagesWithFinal(6)));

      expectSeason(view, stages: 6);
      expect(view.rules.title, 'Valem os 4 melhores de 6');
      expect(
        (view.pages.last as LeagueFinalPage).standing!.note,
        'Fora por ${pts('80')}. Falta a Etapa 6.',
      );
      expect(view.initialPageIndex, 5);
    });

    test('painel web: planejadas 6 já contam a final', () {
      for (final stages in [
        stagesWithFinal(5),
        [for (var n = 1; n <= 5; n++) stageOf(n)],
      ]) {
        final view = seasonView(league: leagueOf(stages: stages));

        expectSeason(view, stages: 5);
        expect(view.rules.title, 'Valem os 4 melhores de 5');
        expect(view.initialPageIndex, 5);
      }
    });

    test('painel web com etapa por criar: só a comum vira prevista', () {
      final view = seasonView(league: leagueOf(stages: stagesWithFinal(4)));

      expect(
        view.pages.whereType<LeagueStagePlannedPage>().single.stageLabel,
        'Etapa 5',
      );
      expect(view.pages, hasLength(6));
    });

    test('sem planejadas: valem as comuns criadas', () {
      final view = seasonView(
        league: leagueOf(stages: stagesWithFinal(6), planned: null),
      );
      expectSeason(view, stages: 6);
    });

    test('a etapa existe com a opção da liga desligada: há final', () {
      final view = seasonView(
        league: leagueOf(stages: stagesWithFinal(5), grandFinal: false),
      );
      expectSeason(view, stages: 5);
      expect(view.rules.finalTitle, 'As 8 primeiras vão à Grande Final');
    });

    test('liga que só criou a final', () {
      final view = visitorView(
        league: leagueOf(stages: [grandFinalStage()], planned: null),
        teams: [],
      );
      expect(view.pages, hasLength(2));
      expect(view.pages.first, isA<LeagueStagePlannedPage>());
      expect(view.pages.last, isA<LeagueFinalPage>());
    });

    test('pontos da final: descarte citado pelo nome, sem célula própria', () {
      final view = seasonView(
        league: leagueOf(
          stages: [
            for (var n = 1; n <= 5; n++) stageOf(n),
            grandFinalStage(order: 6, tournamentIds: ['t6']),
          ],
        ),
        teams: [
          teamEntry(biaTeamId, [
            for (var n = 1; n <= 4; n++) stageResult(n, 1),
            stageResult(6, 9),
          ]),
        ],
      );
      final row = view.categories.first.teams.rows.single;
      expect(
        row.summary,
        'Fez ${pts('2.120')}. Descartou 120 da Grande Final.',
      );
      expect(row.campaign, hasLength(5));
      expect(row.campaign.last.pointsLabel, 'sem pts');
    });
  });

  group('etapa sem torneio no catálogo', () {
    Map<String, DiscoveryTournament> without(
      String id, [
      Map<String, DiscoveryTournament>? from,
    ]) => {...from ?? seasonTournaments()}..remove(id);

    /// Ninguém pontuou na Etapa 2: ela foi cancelada.
    List<LeagueTeamRankingEntry> withoutStage2() => [
      for (final entry in fiEntries())
        teamEntry(entry.teamId, [
          for (final result in entry.stageResults)
            if (result.stageOrder != 2) result,
        ]),
    ];

    LeagueSeasonView cancelled({Map<String, DiscoveryTournament>? from}) =>
        seasonView(
          tournaments: without('t2', from),
          teams: withoutStage2(),
          athletes: const [],
        );

    test('cancelada fica para trás: a tela abre na Etapa 6', () {
      final view = cancelled();

      expect(view.initialPageIndex, 5);
      final page = _donePage(view, 1);
      expect(page.statusLabel, 'Sem resultados');
      expect(page.tournamentId, '');
      expect(page.podium, isEmpty);
      expect(
        page.missedNote,
        'Sem pontos nesta etapa. Seus outros 4 resultados contam.',
      );
      expect(view.marks[1].kind, LeagueSeasonMarkKind.doneMissed);
      expect(view.categories.first.progressNote, 'Após 5 de 6 etapas.');
      expect(
        (view.pages.last as LeagueFinalPage).standing!.note,
        endsWith('Falta a Etapa 6.'),
      );
    });

    test('a temporada consegue encerrar', () {
      final view = cancelled(from: endedTournaments());

      expect(view.initialPageIndex, 6);
      expect(
        (view.pages.last as LeagueFinalPage).cutLabel,
        startsWith('Corte: '),
      );
    });

    test('só por link, com pontos no ranking: encerrada com resultado', () {
      // Última etapa e sem data: só o ranking diz que ela foi jogada.
      final view = seasonView(
        league: leagueOf(stages: [stageOf(1), stageOf(2)], planned: null),
        tournaments: without('t2'),
        teams: [
          teamEntry(biaTeamId, [stageResult(2, 1)]),
        ],
        athletes: const [],
      );

      final page = _donePage(view, 1);
      expect(page.statusLabel, 'Encerrada');
      expect(page.tournamentId, '');
      expect(page.podium, isEmpty);
      expect(page.viewerResult!.placeLabel, '1º');
    });

    test('pontos só no ranking por atleta também encerram', () {
      final view = visitorView(
        league: leagueOf(stages: [stageOf(1), stageOf(2)], planned: null),
        tournaments: without('t2'),
        teams: [],
      );
      expect(view.pages[1], isA<LeagueStageFinishedPage>());
    });

    test('a data passou: encerrada no dia seguinte, não no próprio dia', () {
      LeagueSeasonPage at(DateTime now) => seasonView(
        league: leagueOf(
          stages: [
            stageOf(
              1,
              startAt: DateTime(2026, 12, 22),
              endAt: DateTime(2026, 12, 23),
            ),
          ],
          planned: 1,
        ),
        tournaments: const {},
        teams: [],
        athletes: const [],
        now: now,
      ).pages.first;

      expect(at(DateTime(2026, 12, 23, 22)), isA<LeagueStagePlannedPage>());
      expect(at(DateTime(2026, 12, 24, 8)), isA<LeagueStageFinishedPage>());
    });

    test('etapa futura continua prevista', () {
      final last = seasonView(tournaments: without('t6'));
      expect(last.pages[5], isA<LeagueStagePlannedPage>());
      expect(last.initialPageIndex, 5);

      // Com data por vir, a etapa seguinte já aberta não a encerra.
      final dated = seasonView(
        league: leagueOf(
          stages: [
            for (var n = 1; n <= 4; n++) stageOf(n),
            stageOf(5, startAt: DateTime(2027, 1, 9)),
            stageOf(6),
          ],
        ),
        tournaments: without('t5'),
        teams: [],
        athletes: const [],
      );
      expect(dated.pages[4], isA<LeagueStagePlannedPage>());
    });
  });

  group('initialPageIndex', () {
    test('primeira etapa que não acabou', () {
      expect(seasonView().initialPageIndex, 5);
    });

    test('todas encerradas: a Grande Final', () {
      expect(seasonView(tournaments: endedTournaments()).initialPageIndex, 6);
    });

    test('todas encerradas e sem Grande Final: a última etapa', () {
      final view = seasonView(
        league: leagueOf(grandFinal: false),
        tournaments: endedTournaments(),
      );
      expect(view.initialPageIndex, 5);
      expect(view.pages, hasLength(6));
    });

    test('Grande Final sem vagas não tem página', () {
      expect(seasonView(league: leagueOf(spots: 0)).pages, hasLength(6));
    });
  });

  group('trilho', () {
    test('de quem disputa: colocação, falta, aberta e taça', () {
      final marks = seasonView().marks;

      expect(marks.map((m) => m.kind), [
        LeagueSeasonMarkKind.doneWithResult,
        LeagueSeasonMarkKind.doneMissed,
        LeagueSeasonMarkKind.doneWithResult,
        LeagueSeasonMarkKind.doneWithResult,
        LeagueSeasonMarkKind.doneWithResult,
        LeagueSeasonMarkKind.open,
        LeagueSeasonMarkKind.grandFinal,
      ]);
      expect(marks.map((m) => m.label), ['9º', '', '5º', '9º', '9º', 'E6', '']);
      expect(marks.map((m) => m.caption), [
        'ago',
        'set',
        'out',
        'nov',
        'dez',
        'jan',
        'mar',
      ]);
      expect(marks[2].semanticLabel, 'Etapa 3, encerrada. Sua dupla: quartas');
      expect(marks[1].semanticLabel, 'Etapa 2, encerrada, sem pontos');
      expect(marks[5].semanticLabel, 'Etapa 6, inscrições abertas');
      expect(marks[6].semanticLabel, 'Grande Final, em março');
    });

    test('colocação exata e fase de grupos', () {
      final view = seasonView(
        teams: [
          teamEntry(biaTeamId, [
            stageResult(1, 3),
            const LeagueStageResult(
              tournamentId: 't2',
              place: 0,
              points: 20,
              stageOrder: 2,
              placementBucket: 'groups',
            ),
            stageResult(3, 17),
            const LeagueStageResult(
              tournamentId: 't4',
              place: 0,
              points: 10,
              stageOrder: 4,
            ),
          ]),
        ],
      );
      final marks = view.marks;

      expect(marks.take(4).map((m) => m.label), ['3º', 'Gr', '17º', '•']);
      // A página repete o número do trilho; só o que não tem número vai por
      // extenso.
      expect(
        [
          for (var i = 0; i < 4; i++)
            _donePage(view, i).viewerResult!.placeLabel,
        ],
        ['3º', 'Grupos', '17º', 'Jogou'],
      );
      expect(marks[0].semanticLabel, 'Etapa 1, encerrada. Sua dupla: 3º lugar');
    });

    test('de quem visita: um visto nas encerradas', () {
      final marks = visitorView().marks;

      expect(
        marks.take(5).map((m) => m.kind),
        everyElement(LeagueSeasonMarkKind.done),
      );
      expect(marks.first.semanticLabel, 'Etapa 1, encerrada');
    });

    test('ao vivo, em breve e abertura futura', () {
      LeagueSeasonMark sixth(DiscoveryTournament stage6) =>
          seasonView(tournaments: seasonTournaments(stage6: stage6)).marks[5];

      expect(
        sixth(finalStageTournament(status: TournamentListingStatus.live)).kind,
        LeagueSeasonMarkKind.live,
      );
      final upcoming = sixth(
        finalStageTournament(status: TournamentListingStatus.bracketsReady),
      );
      expect(upcoming.kind, LeagueSeasonMarkKind.upcoming);
      expect(upcoming.semanticLabel, 'Etapa 6, em breve');
      expect(
        sixth(finalStageTournament(opensAt: DateTime(2027, 1, 2))).kind,
        LeagueSeasonMarkKind.upcoming,
      );
    });

    test('Grande Final sem data', () {
      final view = seasonView(league: leagueOf(hasSeasonEnd: false));
      expect(view.marks.last.caption, 'final');
      expect(view.marks.last.semanticLabel, 'Grande Final');
    });
  });

  group('etapa aberta', () {
    test('torneio, data, lugar e contagem', () {
      final page = _openPage(seasonView());

      expect(page.stageLabel, 'Etapa 6');
      expect(page.tournamentId, 't6');
      expect(page.tournamentName, 'Open de Verão Areia Viva');
      expect(page.statusLabel, 'Inscrições abertas');
      expect(page.statusTone, SpotlightTone.win);
      expect(page.statusPulses, isFalse);
      expect(page.dateLine, '16 e 17 jan 2027, sáb e dom');
      expect(page.placeLine, 'Arena Areia Viva, Goiânia');
      expect(
        (page.headline.lead, page.headline.value, page.headline.unit),
        ('Faltam', '24', 'dias'),
      );
    });

    test('contagem por dia de calendário', () {
      (String, String, String) headline(DateTime now) {
        final h = _openPage(seasonView(now: now)).headline;
        return (h.lead, h.value, h.unit);
      }

      expect(headline(DateTime(2027, 1, 14, 23)), ('Faltam', '2', 'dias'));
      expect(headline(DateTime(2027, 1, 15, 23, 50)), ('', 'Amanhã', ''));
      expect(headline(DateTime(2027, 1, 16, 7)), ('', 'Hoje', ''));
      expect(headline(DateTime(2027, 1, 17, 7)), ('', 'Hoje', ''));
    });

    test('ao vivo', () {
      LeagueStageOpenPage live(int count) => _openPage(
        seasonView(
          tournaments: seasonTournaments(
            stage6: finalStageTournament(
              status: TournamentListingStatus.live,
              live: count,
            ),
          ),
        ),
      );

      final page = live(3);
      expect(page.statusLabel, 'Ao vivo');
      expect(page.statusTone, SpotlightTone.live);
      expect(page.statusPulses, isTrue);
      expect(page.headline.value, 'Ao vivo');
      expect(page.headline.unit, '3 jogos agora');
      expect(live(1).headline.unit, '1 jogo agora');
      expect(live(0).headline.unit, '');
      expect(live(0).statusPulses, isFalse);
    });

    test('programado é "Em breve"', () {
      final page = _openPage(
        seasonView(
          tournaments: seasonTournaments(
            stage6: finalStageTournament(
              status: TournamentListingStatus.scheduled,
            ),
          ),
        ),
      );
      expect(page.statusLabel, 'Em breve');
      expect(page.statusTone, SpotlightTone.muted);
    });

    test('etapa de dois torneios: vale o que tem a categoria de quem olha', () {
      final view = seasonView(
        league: leagueOf(
          stages: [
            stageOf(6, tournamentIds: ['masc', 'fem']),
          ],
          planned: 1,
        ),
        tournaments: {
          'masc': tournamentOf(
            'masc',
            name: 'Open Masculino',
            start: DateTime(2027, 1, 30),
            end: DateTime(2027, 2, 2),
            status: TournamentListingStatus.open,
            offers: [offerOf('mo')],
          ),
          'fem': tournamentOf(
            'fem',
            name: 'Open Feminino',
            start: DateTime(2027, 1, 16),
            end: DateTime(2027, 1, 16),
            location: 'Local a confirmar',
            status: TournamentListingStatus.open,
            offers: [offerOf(fiCategoryId)],
          ),
        },
      );

      final page = _openPage(view, 0);
      expect(page.tournamentId, 'fem');
      expect(page.dateLine, '16 jan 2027, sáb');
      expect(page.placeLine, 'Goiânia');
      final other = page.otherTournaments.single;
      expect(other.tournamentId, 'masc');
      expect(other.name, 'Open Masculino');
      expect(other.detail, '30 jan a 2 fev · Arena Areia Viva');
    });
  });

  group('frase que liga ao ranking', () {
    LeagueStageStandingNote standing(LeagueSeasonView view) =>
        _openPage(view).standing!;

    test('fora da zona, com os N resultados já feitos', () {
      final note = standing(seasonView());

      expect(
        note.strong,
        'Você está ${pts('80')} atrás da zona da Grande Final.',
      );
      expect(
        note.text,
        'Seu pior resultado que conta é ${pts('120')}. '
        'Um melhor aqui entra no lugar dele.',
      );
    });

    test('dentro da zona', () {
      expect(
        standing(seasonView(viewerTeamIds: {marinaTeamId})).strong,
        'Você está na zona da Grande Final.',
      );
    });

    test('empate em pontos com a última vaga', () {
      final view = seasonView(
        league: leagueOf(spots: 1),
        teams: [
          teamEntry('a', [stageResult(1, 1)]),
          teamEntry(biaTeamId, [stageResult(2, 1)]),
        ],
      );
      expect(
        standing(view).strong,
        'Sua dupla está empatada em pontos com a última vaga da Grande Final.',
      );
      expect(standing(view).text, 'O que você fizer aqui soma ao seu total.');
    });

    test('sem Grande Final não cita a zona', () {
      expect(
        standing(seasonView(league: leagueOf(grandFinal: false))).strong,
        'Você está em 9º no Feminino Intermediário.',
      );
    });

    test('quem já pontuou na etapa em curso não lê projeção', () {
      LeagueStageStandingNote live(List<LeagueStageResult> results) => standing(
        seasonView(
          teams: [
            for (final entry in fiEntries())
              if (entry.teamId != biaTeamId) entry,
            teamEntry(biaTeamId, results),
          ],
          tournaments: seasonTournaments(
            stage6: finalStageTournament(status: TournamentListingStatus.live),
          ),
        ),
      );

      final few = live([stageResult(6, 9)]);
      expect(few.strong, startsWith('Você está '));
      expect(few.text, '');
      final many = live([
        for (final n in [1, 3, 4, 5, 6]) stageResult(n, 9),
      ]);
      expect(many.strong, startsWith('Você está '));
      expect(many.text, '');
    });

    test('todas as etapas contam: sempre soma', () {
      const mode = LeaguePointsCountingMode.allStages;
      expect(
        standing(
          seasonView(
            league: leagueOf(mode: mode),
            teams: fiEntries(mode: mode),
          ),
        ).text,
        'O que você fizer aqui soma ao seu total.',
      );
    });

    test('visitante: a regra do circuito', () {
      final note = standing(visitorView());
      expect(note.strong, 'Circuito de 6 etapas.');
      expect(
        note.text,
        'Valem os 4 melhores resultados da dupla. '
        'As 8 primeiras vão à Grande Final em março.',
      );
      final all = standing(
        visitorView(
          league: leagueOf(
            mode: LeaguePointsCountingMode.allStages,
            grandFinal: false,
          ),
        ),
      );
      expect(all.text, 'Todos os resultados da dupla entram na soma.');
    });
  });

  group('etapa encerrada', () {
    test('com resultado que conta', () {
      final page = _donePage(seasonView(), 2);

      expect(page.statusLabel, 'Encerrada');
      expect(page.tournamentName, 'Open Pé na Areia');
      expect(page.dateLine, '10 e 11 out 2026, sáb e dom');
      expect(page.dateTitle, '10 e 11 out');
      expect(page.viewerResult!.placeLabel, '5º');
      expect(page.viewerResult!.pointsLabel, pts('200'));
      expect(page.viewerResult!.counts, isTrue);
      expect(page.viewerResult!.note, 'Conta para o ranking');
      expect(page.missedNote, isNull);
      expect(page.enrolledLabel, isNull);
    });

    test('resultado descartado', () {
      final result = _donePage(
        seasonView(viewerTeamIds: {marinaTeamId}),
        3,
      ).viewerResult!;
      expect(result.placeLabel, '3º');
      expect(result.counts, isFalse);
      expect(result.note, 'Descartado: os 4 melhores valem mais');
    });

    test('a soma não fecha com o servidor: nada sobre contar', () {
      final view = seasonView(
        teams: [
          teamEntry(biaTeamId, [
            for (var n = 1; n <= 5; n++) stageResult(n, 1),
          ], total: 999),
        ],
      );
      expect(_donePage(view, 0).viewerResult!.note, '');
      expect(_donePage(view, 4).viewerResult!.note, '');
      expect(_openPage(view).standing!.text, '');

      final missed = seasonView(
        teams: [
          teamEntry(biaTeamId, [
            for (final n in [1, 3, 4, 5]) stageResult(n, 1),
          ], total: 999),
        ],
      );
      expect(_donePage(missed, 1).missedNote, 'Sem pontos nesta etapa.');
    });

    test('pódio da categoria na ordem do desenho', () {
      final page = _donePage(seasonView(), 2);

      expect(page.podiumCategoryName, 'Feminino Intermediário');
      expect(page.podium.map((s) => s.placeLabel), ['2º', '1º', '3º']);
      final champion = page.podium[1];
      expect(champion.teamId, marinaTeamId);
      expect(champion.nameLines, ['Marina Prado', 'Jú Sampaio']);
      expect(champion.initials, ['MP', 'JS']);
      expect(
        champion.semanticLabel,
        '1º lugar: Marina Prado e Jú Sampaio. Perfil da dupla',
      );
      expect(page.scoredLabel, '13 duplas pontuaram');
    });

    test('pódio incompleto, e sem campeão não há pódio', () {
      LeagueStageFinishedPage first(List<LeagueTeamRankingEntry> teams) =>
          _donePage(seasonView(teams: teams), 0);

      final page = first([
        teamEntry('a', [stageResult(1, 1)]),
        teamEntry('b', [stageResult(1, 2)]),
      ]);
      expect(page.podium.map((s) => s.place), [2, 1]);

      final noChampion = first([
        teamEntry('b', [stageResult(1, 2)]),
      ]);
      expect(noChampion.podium, isEmpty);
      expect(noChampion.scoredLabel, '1 dupla pontuou');
      expect(first([]).scoredLabel, isNull);
    });

    test('sem resultado: a frase cita os outros resultados', () {
      expect(
        _donePage(seasonView(), 1).missedNote,
        'Sem pontos nesta etapa. Seus outros 4 resultados contam.',
      );
      String? missedWith(int count) => _donePage(
        seasonView(
          teams: [
            teamEntry(biaTeamId, [
              for (var i = 0; i < count; i++)
                stageResult(i == 0 ? 1 : i + 2, 9),
            ]),
          ],
        ),
        1,
      ).missedNote;
      expect(
        missedWith(1),
        'Sem pontos nesta etapa. Seu outro resultado conta.',
      );
      expect(missedWith(0), 'Sem pontos nesta etapa.');
      expect(
        missedWith(5),
        'Sem pontos nesta etapa. Valem os seus 4 melhores resultados.',
      );
    });

    test('jogou a etapa por outra dupla: não diz que ficou sem pontos', () {
      final view = seasonView(
        viewerTeamIds: {biaTeamId, 'outra'},
        teams: [
          ...fiEntries(),
          teamEntry('outra', [stageResult(2, 17)]),
        ],
      );

      expect(
        _donePage(view, 1).missedNote,
        'Você jogou por outra dupla. Ela pontua à parte.',
      );
      expect(
        view.marks[1].semanticLabel,
        'Etapa 2, encerrada. Você jogou por outra dupla',
      );
    });

    test('visitante: inscritos na etapa, sem resultado', () {
      final page = _donePage(visitorView(), 0);
      expect(page.enrolledLabel, '52 duplas inscritas na etapa');
      expect(page.viewerResult, isNull);
      expect(page.missedNote, isNull);

      final unknown = visitorView(tournaments: {'t1': tournamentOf('t1')});
      expect(_donePage(unknown, 0).enrolledLabel, isNull);
    });

    test('dois torneios na etapa: vale o melhor resultado', () {
      final view = seasonView(
        league: leagueOf(
          stages: [
            stageOf(1, tournamentIds: ['t1', 't2']),
          ],
          planned: 1,
        ),
        teams: [
          teamEntry(biaTeamId, [stageResult(1, 9), stageResult(2, 1)]),
        ],
      );
      final page = _donePage(view, 0);
      expect(page.viewerResult!.pointsLabel, pts('500'));
      expect(page.otherTournaments.single.tournamentId, 't2');
    });
  });
}
