import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/organizer/presentation/home/organizer_home_events.dart';
import 'package:nexago_app/features/organizer/presentation/home/organizer_home_tablet_layout.dart';

const _events = <Map<String, dynamic>>[
  {
    'id': 'goias',
    '_kind': 'tournament',
    'name': 'Copa Goiás',
    'locationName': 'Arena ErreJota',
    'listingStatus': 'open',
  },
  {
    'id': 'vh',
    '_kind': 'tournament',
    'name': 'Copa VH',
    'locationName': 'Vegeton Beach Club',
    'listingStatus': 'closed',
  },
  {
    'id': 'etapa',
    '_kind': 'tournament',
    'name': 'Etapa 2',
    'leagueId': 'liga',
    'listingStatus': 'open',
  },
  {
    'id': 'liga',
    '_kind': 'league',
    'name': 'Liga Cerrado',
    'city': 'Goiânia',
    'listingStatus': 'draft',
  },
];

List<String?> _ids(List<Map<String, dynamic>> events) =>
    events.map((e) => e['id'] as String?).toList();

void main() {
  test('liga em escada nunca é rascunho editável no app', () {
    final event = {'format': 'ladder', 'listingStatus': 'draft'};
    expect(isLadderLeagueEvent(event), isTrue);
    expect(isOrganizerEventDraft(event), isFalse);
    expect(isOrganizerEventDraft({'listingStatus': 'draft'}), isTrue);
  });

  group('filterOrganizerEvents', () {
    test('Tudo mantém todos os eventos na ordem recebida', () {
      final result = filterOrganizerEvents(_events, OrganizerEventFilter.all);
      expect(_ids(result), ['goias', 'vh', 'etapa', 'liga']);
    });

    test('Ligas mostra só documentos de liga', () {
      final result =
          filterOrganizerEvents(_events, OrganizerEventFilter.leagues);
      expect(_ids(result), ['liga']);
    });

    test('Torneios deixa de fora a etapa que pertence a uma liga', () {
      final result =
          filterOrganizerEvents(_events, OrganizerEventFilter.tournaments);
      expect(_ids(result), ['goias', 'vh']);
    });

    test('busca ignora acento e caixa no nome', () {
      final result = filterOrganizerEvents(
        _events,
        OrganizerEventFilter.all,
        query: 'COPA GOIAS',
      );
      expect(_ids(result), ['goias']);
    });

    test('busca também encontra pelo local e pela cidade da liga', () {
      expect(
        _ids(
          filterOrganizerEvents(
            _events,
            OrganizerEventFilter.all,
            query: 'vegeton',
          ),
        ),
        ['vh'],
      );
      expect(
        _ids(
          filterOrganizerEvents(
            _events,
            OrganizerEventFilter.all,
            query: 'goiânia',
          ),
        ),
        ['liga'],
      );
    });

    test('busca combina com o filtro', () {
      final result = filterOrganizerEvents(
        _events,
        OrganizerEventFilter.leagues,
        query: 'copa',
      );
      expect(result, isEmpty);
    });

    test('busca em branco não filtra nada', () {
      final result = filterOrganizerEvents(
        _events,
        OrganizerEventFilter.all,
        query: '   ',
      );
      expect(result, hasLength(_events.length));
    });
  });

  test('countClosedOrganizerEvents conta só inscrições encerradas', () {
    expect(countClosedOrganizerEvents(_events), 1);
    expect(countClosedOrganizerEvents(const []), 0);
  });

  group('organizerEventListingStatus', () {
    test('usa listingStatus, senão status, normalizado', () {
      expect(organizerEventListingStatus({'listingStatus': ' OPEN '}), 'open');
      expect(organizerEventListingStatus({'status': 'brackets_ready'}),
          'brackets ready');
    });

    test('sem nenhum dos dois, é rascunho', () {
      expect(organizerEventListingStatus(const {}), 'draft');
    });
  });

  group('organizerEventIsSoon', () {
    final now = DateTime(2026, 12, 10, 12);

    test('evento nos próximos 14 dias', () {
      expect(
        organizerEventIsSoon({'startAt': DateTime(2026, 12, 20)}, now: now),
        isTrue,
      );
    });

    test('evento distante ou já terminado não conta', () {
      expect(
        organizerEventIsSoon({'startAt': DateTime(2027, 2, 1)}, now: now),
        isFalse,
      );
      expect(
        organizerEventIsSoon(
          {'startAt': DateTime(2026, 12, 1), 'endAt': DateTime(2026, 12, 2)},
          now: now,
        ),
        isFalse,
      );
    });

    test('sem data não conta', () {
      expect(organizerEventIsSoon(const {}, now: now), isFalse);
    });
  });

  group('OrganizerHomeLayoutMode.resolve', () {
    OrganizerHomeLayoutMode resolve(double width, {bool hasRail = true}) =>
        OrganizerHomeLayoutMode.resolve(width: width, hasRail: hasRail);

    test('sem barra lateral é sempre o layout do celular', () {
      // Celular deitado é largo, mas a casca segue com a barra de baixo.
      expect(resolve(844, hasRail: false), OrganizerHomeLayoutMode.compact);
      expect(resolve(1278, hasRail: false), OrganizerHomeLayoutMode.compact);
    });

    test('janela estreita com barra lateral fica no celular', () {
      expect(resolve(599), OrganizerHomeLayoutMode.compact);
    });

    test('iPad em pé usa o layout de retrato', () {
      expect(resolve(600), OrganizerHomeLayoutMode.tabletPortrait); // limite
      expect(resolve(656), OrganizerHomeLayoutMode.tabletPortrait); // mini
      expect(resolve(746), OrganizerHomeLayoutMode.tabletPortrait); // 11"
      expect(resolve(936), OrganizerHomeLayoutMode.tabletPortrait); // 13"
      expect(resolve(999), OrganizerHomeLayoutMode.tabletPortrait);
    });

    test('iPad deitado usa o layout com coluna lateral', () {
      expect(resolve(1000), OrganizerHomeLayoutMode.tabletLandscape);
      expect(resolve(1106), OrganizerHomeLayoutMode.tabletLandscape); // 11"
      expect(resolve(1278), OrganizerHomeLayoutMode.tabletLandscape); // 13"
    });
  });
}
