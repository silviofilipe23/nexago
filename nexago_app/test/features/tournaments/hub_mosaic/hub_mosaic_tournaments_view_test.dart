import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/compete_hub_card_labels.dart';
import 'package:nexago_app/features/tournaments/domain/hub_mosaic/hub_mosaic_tournaments_view.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';

import 'hub_mosaic_tournaments_test_support.dart';

final _now = DateTime(2026, 12, 19, 15);

HubMosaicTournamentsView _view(
  List<DiscoveryTournament>? tournaments, {
  bool isLoading = false,
}) =>
    HubMosaicTournamentsView.from(
      tournaments: tournaments,
      preview: tournaments ?? const [],
      isLoading: isLoading,
      now: _now,
    );

String _dates(DateTime start, [DateTime? end]) => hubMosaicTournamentDates(
      hubTournament('a', start: start, end: end),
      now: _now,
    );

void main() {
  group('contagens', () {
    test('soma abertos e jogos ao vivo', () {
      final view = _view([
        hubTournament('a'),
        hubTournament('b', liveMatches: 2),
        hubTournament('c', status: TournamentListingStatus.completed),
      ]);

      expect(view.openCount, 2);
      expect(view.liveLabel, '2 jogos ao vivo');
      expect(
        view.semanticsLabel,
        'Torneios e ligas. 2 com inscrições abertas, 2 jogos ao vivo',
      );
    });

    test('sem lista, não afirma que nada está aberto', () {
      for (final isLoading in [true, false]) {
        final view = _view(null, isLoading: isLoading);
        expect(view.message, competeHubTournamentsFallbackDescription);
        expect(view.hasOpen, isFalse);
        expect(view.isLoading, isLoading);
      }
    });

    test('lista vazia usa o texto de nada aberto', () {
      final view = _view(const []);
      expect(view.message, competeHubTournamentsIdleDescription);
      expect(
        view.semanticsLabel,
        'Torneios e ligas. $competeHubTournamentsIdleDescription',
      );
    });

    test('o atalho ao vivo só tem destino com um torneio jogando', () {
      final one = [hubTournament('a'), hubTournament('b', liveMatches: 1)];
      expect(_view(one).onlyLiveTournamentId, 'b');
      expect(_view(one).liveMatchesShort, '1 jogo');
      expect(
        _view([...one, hubTournament('c', liveMatches: 3)])
            .onlyLiveTournamentId,
        isNull,
      );
    });
  });

  group('datas', () {
    test('um dia, intervalo no mês e intervalo entre meses', () {
      expect(_dates(DateTime(2027, 1, 9)), '9 jan');
      expect(_dates(DateTime(2027, 1, 16), DateTime(2027, 1, 17)), '16–17 jan');
      expect(
        _dates(DateTime(2027, 1, 30), DateTime(2027, 2, 2)),
        '30 jan – 2 fev',
      );
    });

    test('acontecendo agora fala em hoje', () {
      final today = DateTime(2026, 12, 19);
      expect(_dates(today), 'Hoje');
      expect(_dates(today, DateTime(2026, 12, 20)), 'Hoje e amanhã');
      expect(_dates(today, DateTime(2026, 12, 22)), 'Até 22 dez');
      expect(_dates(DateTime(2026, 12, 18), today), 'Hoje');
    });

    test('sem data no documento, não vira "Hoje"', () {
      final t = hubTournament('a', dateLabel: 'Data a confirmar', start: _now);
      expect(hubMosaicTournamentDates(t, now: _now), 'Data a confirmar');
    });
  });

  group('item da faixa', () {
    HubMosaicTournamentItem item(DiscoveryTournament t) =>
        HubMosaicTournamentItem.from(t, now: _now);

    test('ao vivo leva o estado antes do esporte', () {
      final live = item(
        hubTournament('a', status: TournamentListingStatus.live),
      );
      expect(live.isLive, isTrue);
      expect(live.eyebrow, 'AO VIVO · VÔLEI DE PRAIA');
    });

    test('torneio que já passou diz que encerrou', () {
      final past = item(
        hubTournament(
          'a',
          status: TournamentListingStatus.completed,
          start: DateTime(2026, 11, 2),
          sport: 'beachTennis',
        ),
      );
      expect(past.eyebrow, 'ENCERRADO · BEACH TENNIS');
      expect(past.meta, '2 nov · Arena Praia Norte');
    });

    test('só mostra o que o torneio tem', () {
      final noVenue = hubTournament(
        'a',
        start: DateTime(2027, 1, 9),
        location: 'Local a confirmar',
        sport: '',
      );
      expect(item(noVenue).meta, '9 jan · Porto Alegre');
      expect(item(noVenue).eyebrow, 'TORNEIO');

      final noPlace = hubTournament(
        'b',
        start: DateTime(2027, 1, 9),
        location: 'Local a confirmar',
        city: 'Cidade a confirmar',
      );
      expect(item(noPlace).meta, '9 jan');
    });
  });
}
