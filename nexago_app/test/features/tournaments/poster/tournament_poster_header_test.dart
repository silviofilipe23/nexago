import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/tournaments/domain/discovery_spotlight_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_poster_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_poster_models.dart';

import 'tournament_poster_test_support.dart';

TournamentPosterView _view(TournamentDetail t, {DateTime? now}) =>
    buildTournamentPosterView(
      TournamentPosterInput(tournament: t, now: now ?? posterNow),
    );

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  group('momento', () {
    TournamentPosterMoment momentOf(
      TournamentDetail t,
      DateTime now, {
      String? myMatchStatus,
    }) => buildTournamentPosterView(
      TournamentPosterInput(
        tournament: t,
        now: now,
        teamIdsByCategoryId: const {'fem': 'me'},
        cards: [
          if (myMatchStatus != null)
            posterCard('m', status: myMatchStatus, at: eventAt(15, 40)),
        ],
      ),
    ).moment;

    test('antes do evento é upcoming, mesmo com jogo já marcado', () {
      expect(
        momentOf(
          posterTournament(),
          posterNow,
          myMatchStatus: TournamentMatchStatus.scheduled,
        ),
        TournamentPosterMoment.upcoming,
      );
    });

    test('dia de evento com jogo por fazer é gameDay', () {
      expect(
        momentOf(
          posterTournament(),
          posterGameDay,
          myMatchStatus: TournamentMatchStatus.scheduled,
        ),
        TournamentPosterMoment.gameDay,
      );
    });

    test('jogo encerrado, cancelado ou visitante é running', () {
      for (final status in [
        TournamentMatchStatus.completed,
        TournamentMatchStatus.canceled,
        null,
      ]) {
        expect(
          momentOf(posterTournament(), posterGameDay, myMatchStatus: status),
          TournamentPosterMoment.running,
          reason: '$status',
        );
      }
    });

    test('jogo ao vivo fora da janela também é running', () {
      expect(
        momentOf(posterTournament(liveMatches: 1), posterNow),
        TournamentPosterMoment.running,
      );
    });

    test('concluído é finished; cancelado vence concluído', () {
      expect(
        momentOf(
          posterTournament(status: TournamentListingStatus.completed),
          posterGameDay,
          myMatchStatus: TournamentMatchStatus.scheduled,
        ),
        TournamentPosterMoment.finished,
      );
      expect(
        momentOf(
          posterTournament(
            status: TournamentListingStatus.ended,
            raw: 'cancelled',
          ),
          posterNow,
        ),
        TournamentPosterMoment.cancelled,
      );
    });
  });

  group('cabeçalho', () {
    test('aberto: selo do Palco e esporte em caixa alta', () {
      final header = _view(posterTournament()).header;
      expect(header.statusLabel, 'Inscrições abertas');
      expect(header.statusTone, SpotlightTone.win);
      expect(header.eyebrow, 'VÔLEI DE PRAIA');
      expect(header.barSubtitle, isNull);
      expect(header.dimmed, isFalse);
    });

    test('cancelado: selo vermelho e capa sem cor', () {
      final header = _view(
        posterTournament(
          status: TournamentListingStatus.ended,
          raw: 'Cancelado',
        ),
      ).header;
      expect(header.statusLabel, 'Cancelado');
      expect(header.statusTone, SpotlightTone.live);
      expect(header.dimmed, isTrue);
    });

    test('closed diz inscrições encerradas antes e em andamento no dia', () {
      final t = posterTournament(
        status: TournamentListingStatus.bracketsReady,
        raw: 'closed',
      );
      expect(_view(t).header.statusLabel, 'Inscrições encerradas');
      final during = _view(t, now: posterGameDay).header;
      expect(during.statusLabel, 'Em andamento');
      expect(during.statusTone, SpotlightTone.live);
      expect(during.barSubtitle, 'Em andamento');
    });

    test('prazo vencido com status open diz inscrições encerradas', () {
      final t = posterTournament(closesAt: DateTime(2026, 12, 20));
      final before = _view(t).header;
      expect(before.statusLabel, 'Inscrições encerradas');
      expect(before.statusTone, SpotlightTone.muted);
      final during = _view(t, now: posterGameDay).header;
      expect(during.statusLabel, 'Em andamento');
    });

    test('evento passado sem conclusão: encerrado, sem pódio', () {
      final now = DateTime(2027, 1, 19, 10);
      for (final (status, raw) in [
        (TournamentListingStatus.open, 'open'),
        (TournamentListingStatus.bracketsReady, 'closed'),
      ]) {
        final t = posterTournament(status: status, raw: raw, singleDay: true);
        final view = _view(t, now: now);
        expect(view.moment, TournamentPosterMoment.finished);
        expect(view.header.statusLabel, 'Inscrições encerradas');
        expect(view.header.statusTone, SpotlightTone.muted);
        expect(view.facts.dateSubtitle, 'terminou há 3 dias');
        expect(view.podium, isEmpty);
        expect(view.categories.single.selectable, isFalse);
      }
      final lastDay = _view(posterTournament(), now: DateTime(2027, 1, 17, 22));
      expect(lastDay.moment, TournamentPosterMoment.running);
    });

    test('closed que já acabou diz concluído', () {
      final t = posterTournament(
        status: TournamentListingStatus.completed,
        raw: 'closed',
      );
      expect(
        _view(t, now: DateTime(2027, 1, 20)).header.statusLabel,
        'Concluído',
      );
    });

    test('conta os jogos ao vivo na barra', () {
      final header = buildTournamentPosterView(
        TournamentPosterInput(
          tournament: posterTournament(status: TournamentListingStatus.live),
          now: posterGameDay,
          cards: [
            for (final id in ['x', 'y'])
              posterCard(id, a: 'rj', status: TournamentMatchStatus.inProgress),
          ],
        ),
      ).header;
      expect(header.barSubtitle, 'Em andamento · 2 jogos ao vivo');
      expect(header.statusPulses, isTrue);
    });

    test('inscrição aberta no próprio dia segue anunciada', () {
      final header = _view(posterTournament(), now: posterGameDay).header;
      expect(header.statusLabel, 'Inscrições abertas');
      expect(header.barSubtitle, isNull);
    });

    test('etapa de liga entra no eyebrow; esporte desconhecido some', () {
      expect(
        _view(posterTournament(leagueId: 'l1', stageOrder: 2)).header.eyebrow,
        'VÔLEI DE PRAIA · 2ª ETAPA',
      );
      expect(
        _view(
          posterTournament(leagueId: 'l1', stageOrder: 2, stageName: 'Final'),
        ).header.eyebrow,
        'VÔLEI DE PRAIA · FINAL',
      );
      expect(_view(posterTournament(sport: '')).header.eyebrow, '');
      expect(_view(posterTournament(sport: 'xyz')).header.eyebrow, '');
    });
  });

  group('datas', () {
    void expectDates(
      TournamentDetail t,
      String title,
      String subtitle, {
      DateTime? now,
    }) {
      final facts = _view(t, now: now).facts;
      expect(facts.dateTitle, title);
      expect(facts.dateSubtitle, subtitle);
    }

    test('um dia', () {
      expectDates(
        posterTournament(singleDay: true),
        '16 jan',
        'sáb, em 24 dias',
      );
      expectDates(
        posterTournament(singleDay: true),
        '16 jan',
        'sáb, amanhã',
        now: DateTime(2027, 1, 15, 22),
      );
      expectDates(
        posterTournament(singleDay: true),
        '16 jan',
        'hoje',
        now: posterGameDay,
      );
    });

    test('dois dias, três dias e virada de mês', () {
      expectDates(posterTournament(), '16 e 17 jan', 'sáb e dom, em 24 dias');
      expectDates(
        posterTournament(end: DateTime(2027, 1, 18)),
        '16 a 18 jan',
        'sáb a seg, em 24 dias',
      );
      expectDates(
        posterTournament(
          start: DateTime(2027, 1, 30),
          end: DateTime(2027, 2, 2),
        ),
        '30 jan a 2 fev',
        'sáb a ter, em 38 dias',
      );
    });

    test('durante, com jogo ao vivo, e depois', () {
      expectDates(
        posterTournament(liveMatches: 2),
        '16 e 17 jan',
        'hoje, dia 1 de 2',
        now: posterGameDay,
      );
      final done = posterTournament(status: TournamentListingStatus.completed);
      expectDates(
        done,
        '16 e 17 jan',
        'terminou há 3 dias',
        now: DateTime(2027, 1, 20, 9),
      );
      expectDates(
        done,
        '16 e 17 jan',
        'terminou ontem',
        now: DateTime(2027, 1, 18, 9),
      );
      expectDates(
        done,
        '16 e 17 jan',
        'terminou hoje',
        now: DateTime(2027, 1, 17, 23),
      );
    });

    test('cancelado não conta dias', () {
      expectDates(
        posterTournament(
          status: TournamentListingStatus.ended,
          raw: 'cancelled',
        ),
        '16 e 17 jan',
        'sáb e dom',
      );
    });
  });

  group('local', () {
    test('cidade placeholder some; o local continua', () {
      final view = _view(
        posterTournament(
          location: 'Local a confirmar',
          city: 'Cidade a confirmar',
        ),
      );
      expect(view.facts.placeTitle, 'Local a confirmar');
      expect(view.facts.placeSubtitle, isNull);
      expect(view.venue.subtitle, isNull);
    });

    test('só placeholder ou vazio: sem busca no mapa', () {
      for (final (location, city, address) in [
        ('Local a confirmar', 'Cidade a confirmar', null),
        ('Local a confirmar', '', ' '),
        ('', 'Cidade a confirmar', 'Local a confirmar'),
      ]) {
        final venue = _view(
          posterTournament(location: location, city: city, address: address),
        ).venue;
        expect(venue.mapsQuery, isEmpty, reason: '$location/$city/$address');
      }
    });

    test('endereço, cidade ou local de verdade mantêm a busca', () {
      String queryOf({String? address, String? city, String? location}) =>
          _view(
            posterTournament(
              location: location ?? 'Local a confirmar',
              city: city ?? 'Cidade a confirmar',
              address: address,
            ),
          ).venue.mapsQuery;
      expect(queryOf(address: 'Av. das Dunas, 480'), 'Av. das Dunas, 480');
      expect(queryOf(city: 'Goiânia'), 'Local a confirmar, Goiânia');
      expect(
        queryOf(location: 'Arena Areia Viva'),
        'Arena Areia Viva, Cidade a confirmar',
      );
    });

    test('endereço vira o título e a busca no mapa', () {
      final venue = _view(
        posterTournament(address: 'Av. das Dunas, 480'),
      ).venue;
      expect(venue.title, 'Av. das Dunas, 480');
      expect(venue.subtitle, 'Goiânia');
      expect(venue.mapsQuery, 'Av. das Dunas, 480');
      expect(_view(posterTournament()).venue.title, 'Arena Areia Viva');
    });
  });

  test('regulamento em branco é nulo', () {
    expect(_view(posterTournament(regulations: '  ')).regulation, isNull);
    expect(
      _view(posterTournament(regulations: ' Set 21 ')).regulation,
      'Set 21',
    );
  });
}
