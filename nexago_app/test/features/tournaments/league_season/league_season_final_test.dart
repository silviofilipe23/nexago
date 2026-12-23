import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/tournaments/domain/discovery_spotlight_models.dart';
import 'package:nexago_app/features/tournaments/domain/league_season/league_season_view.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';

import 'league_season_logic_fixtures.dart';

LeagueFinalPage _finalOf(LeagueSeasonView view) =>
    view.pages.last as LeagueFinalPage;

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  test('quem está fora: vagas, corte e distância em pontos', () {
    final page = _finalOf(seasonView());

    expect(page.title, 'Grande Final');
    expect(page.subtitle, 'Em março · 8 duplas por categoria');
    expect(page.insideTitle, 'Dentro hoje no Feminino Intermediário');
    expect(page.seats, hasLength(8));
    expect(page.seats.first.rankLabel, '1º');
    expect(page.seats.first.name, 'Marina e Jú');
    expect(page.seats.first.semanticLabel, '1º, Marina Prado e Jú Sampaio');
    expect(page.seats.any((s) => s.isViewer), isFalse);
    expect(page.cutLabel, 'Corte hoje: ${pts('640')}');
    final standing = page.standing!;
    expect(standing.rankLabel, '9º');
    expect(standing.title, 'Sua dupla, ${pts('560')}');
    expect(standing.note, 'Fora por ${pts('80')}. Falta a Etapa 6.');
    expect(standing.tone, SpotlightTone.pending);
    expect(
      standing.semanticLabel,
      'Ver o ranking completo. 9º, Bia Rezende e Lara Couto, ${pts('560')}',
    );
    expect(page.emptyMessage, isNull);
  });

  test('quem está dentro', () {
    final page = _finalOf(seasonView(viewerTeamIds: {'fi-08'}));

    expect(page.standing!.note, 'Dentro, com ${pts('80')} de folga');
    expect(page.standing!.tone, SpotlightTone.win);
    expect(page.seats.last.isViewer, isTrue);
  });

  test('empate em pontos na linha de corte, dos dois lados', () {
    LeagueFinalStanding standingOf(String viewer) => _finalOf(
      seasonView(
        league: leagueOf(spots: 1),
        teams: [
          teamEntry('a', [stageResult(1, 1)]),
          teamEntry('b', [stageResult(1, 1)]),
        ],
        viewerTeamIds: {viewer},
      ),
    ).standing!;

    expect(
      standingOf('b').note,
      'Fora, em empate de pontos com a última vaga. Falta a Etapa 6.',
    );
    expect(
      standingOf('a').note,
      'Dentro, em empate de pontos com quem está fora',
    );
  });

  test('visitante vê a última vaga', () {
    final standing = _finalOf(visitorView()).standing!;

    expect(standing.rankLabel, '8º');
    expect(standing.title, 'Aline e Teca, ${pts('640')}');
    expect(standing.note, 'Última vaga hoje. Falta a Etapa 6.');
    expect(standing.tone, SpotlightTone.neutral);
  });

  test('mais de uma etapa por jogar', () {
    final view = seasonView(league: leagueOf(planned: 8));
    expect(
      _finalOf(view).standing!.note,
      'Fora por ${pts('80')}. Faltam 2 etapas.',
    );
  });

  test('categoria sem ninguém não quebra', () {
    final page = _finalOf(visitorView(teams: []));

    expect(page.seats, isEmpty);
    expect(page.standing, isNull);
    expect(page.emptyMessage, 'Ninguém pontuou nesta categoria ainda.');
    expect(page.cutLabel, 'Vagas abertas');
  });

  test('temporada encerrada', () {
    final view = seasonView(tournaments: endedTournaments());
    final page = _finalOf(view);
    expect(page.insideTitle, 'Classificadas no Feminino Intermediário');
    expect(page.cutLabel, 'Corte: ${pts('640')}');
    expect(page.standing!.note, 'Fora por ${pts('80')}.');

    final visitor = _finalOf(visitorView(tournaments: endedTournaments()));
    expect(visitor.standing!.note, 'Última vaga.');
  });

  test('menos duplas que vagas: vagas abertas, sem inventar folga', () {
    final teams = [
      teamEntry('a', [stageResult(1, 1)]),
      teamEntry(biaTeamId, [stageResult(1, 2)]),
    ];
    final page = _finalOf(seasonView(teams: teams));
    expect(page.cutLabel, 'Vagas abertas');
    expect(page.seats, hasLength(2));
    expect(page.standing!.note, 'Dentro: ainda há vagas abertas');

    final visitor = _finalOf(visitorView(teams: teams)).standing!;
    expect(visitor.rankLabel, '1º');
    expect(visitor.note, 'Lidera hoje. Falta a Etapa 6.');
  });

  group('final com torneio', () {
    Map<String, DiscoveryTournament> withFinal(
      TournamentListingStatus status,
    ) => {
      ...endedTournaments(),
      'tf': tournamentOf(
        'tf',
        name: 'Final Areia Viva',
        start: DateTime(2027, 4, 3),
        status: status,
      ),
    };
    final league = leagueOf(
      stages: [
        for (var n = 1; n <= 6; n++) stageOf(n),
        grandFinalStage(tournamentIds: ['tf']),
      ],
    );

    test('leva o torneio e a data dele, também no trilho', () {
      final view = seasonView(
        league: league,
        tournaments: withFinal(TournamentListingStatus.open),
      );
      final page = _finalOf(view);

      expect(page.tournamentId, 'tf');
      expect(page.subtitle, '3 e 4 abr · 8 duplas por categoria');
      expect(view.marks.last.caption, 'abr');
      expect(view.marks.last.semanticLabel, 'Grande Final, em abril');
    });

    test('fora do catálogo: sem torneio, e vale o mês', () {
      final page = _finalOf(
        seasonView(league: league, tournaments: endedTournaments()),
      );
      expect(page.tournamentId, '');
      expect(page.subtitle, 'Em março · 8 duplas por categoria');
      expect(page.cutLabel, startsWith('Corte: '));
    });

    test('a temporada só acaba quando o torneio da final acaba', () {
      LeagueFinalPage at(TournamentListingStatus status) =>
          _finalOf(seasonView(league: league, tournaments: withFinal(status)));

      for (final status in [
        TournamentListingStatus.open,
        TournamentListingStatus.live,
      ]) {
        final page = at(status);
        expect(page.cutLabel, startsWith('Corte hoje'));
        expect(page.insideTitle, startsWith('Dentro hoje'));
        expect(page.standing!.note, 'Fora por ${pts('80')}.');
      }
      final over = at(TournamentListingStatus.completed);
      expect(over.cutLabel, 'Corte: ${pts('640')}');
      expect(over.insideTitle, 'Classificadas no Feminino Intermediário');
    });
  });

  test('sem data e com uma vaga só', () {
    final page = _finalOf(
      seasonView(league: leagueOf(hasSeasonEnd: false, spots: 1)),
    );
    expect(page.subtitle, '1 dupla por categoria');
  });

  test('liga sem categoria', () {
    final view = visitorView(
      league: leagueOf(categories: []),
      teams: [],
    );
    final page = _finalOf(view);
    expect(page.insideTitle, 'Dentro hoje');
    expect(page.seats, isEmpty);
    expect(view.viewerCategoryId, '');
  });
}
