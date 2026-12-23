import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/discovery_spotlight_logic.dart';
import 'package:nexago_app/features/tournaments/domain/discovery_spotlight_models.dart';
import 'package:nexago_app/features/tournaments/domain/league_ranking_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';

final _now = DateTime(2026, 12, 22, 10);

DiscoveryTournament _t(
  String id, {
  String? name,
  String location = 'Arena Jardim',
  String city = 'Goiânia',
  DateTime? start,
  DateTime? end,
  List<TournamentGenderCat> categories = const [TournamentGenderCat.m],
  TournamentFormat format = TournamentFormat.dupla,
  double price = 120,
  int spotsLeft = 10,
  int spotsTotal = 48,
  int enrolled = 0,
  int liveMatches = 0,
  bool featured = false,
  String sport = 'beachVolleyball',
  TournamentListingStatus status = TournamentListingStatus.open,
  List<TournamentCategoryOffer> offers = const [],
  DateTime? opensAt,
  String? managerId,
}) {
  return DiscoveryTournament(
    id: id,
    name: name ?? 'Torneio $id',
    location: location,
    city: city,
    dateLabel: '',
    startDate: start ?? DateTime(2027, 1, 17, 9),
    endDate: end,
    categories: categories,
    format: format,
    priceLabel: '',
    priceValue: price,
    spotsLeft: spotsLeft,
    spotsTotal: spotsTotal,
    status: status,
    featured: featured,
    enrolledCount: enrolled,
    liveMatchesNow: liveMatches,
    sport: sport,
    categoryOffers: offers,
    registrationOpensAt: opensAt,
    managerId: managerId,
  );
}

TournamentCategoryOffer _offer(
  String name, {
  int max = 16,
  int left = 16,
  String level = '',
  int? teamSize,
}) =>
    TournamentCategoryOffer(
      id: 'id-$name',
      name: name,
      entryFee: 100,
      maxTeams: max,
      spotsLeft: left,
      level: level,
      teamSize: teamSize,
    );

MyTournamentRegistration _reg(
  String tournamentId, {
  String? id,
  String categoryId = '',
  TournamentCategoryOffer? category,
  bool waitlist = false,
}) =>
    MyTournamentRegistration(
      registrationId: id ?? 'r-$tournamentId',
      tournamentId: tournamentId,
      tournamentName: 'Torneio $tournamentId',
      dateLabel: '',
      statusLabel: 'Confirmada',
      isPaid: true,
      categoryId: categoryId,
      category: category,
      isWaitlist: waitlist,
    );

DiscoveryLeague _league(
  String id, {
  String name = 'Liga Areia Viva',
  List<List<String>> stages = const [],
  int? planned,
  String? season = '2026/27',
  String? city = 'Goiânia',
  String sport = 'beachVolleyball',
}) =>
    DiscoveryLeague(
      id: id,
      name: name,
      city: city,
      seasonLabel: season,
      sport: sport,
      plannedStagesCount: planned,
      stages: [
        for (final (i, ids) in stages.indexed)
          DiscoveryLeagueStage(
            id: '$id-s$i',
            name: 'Etapa ${i + 1}',
            order: i + 1,
            tournamentIds: ids,
          ),
      ],
    );

DiscoveryLeague _ladder(
  String id, {
  bool open = true,
  List<LeagueStageState> states = const [
    LeagueStageState.done,
    LeagueStageState.done,
    LeagueStageState.current,
    LeagueStageState.upcoming,
  ],
  String sport = 'beachTennis',
}) =>
    DiscoveryLeague(
      id: id,
      name: 'Escada Jardim',
      city: 'Goiânia',
      seasonLabel: 'Verão 2027',
      sport: sport,
      ladderId: id,
      acceptsNewcomers: open,
      listingStatus: 'open',
      seasonEndAt: DateTime(2027, 4),
      categories: const [
        DiscoveryLeagueCategory(id: 'm', name: 'Masc', genderType: 'male'),
      ],
      stages: [
        for (final (i, state) in states.indexed)
          DiscoveryLeagueStage(
            id: '$id-r$i',
            name: 'Rodada ${i + 1}',
            order: i + 1,
            tournamentIds: const [],
            state: state,
            startAt: DateTime(2026, 11 + i),
            endAt: DateTime(2026, 11 + i, 28),
          ),
      ],
    );

/// Liga com duas etapas concluídas, a 3ª em 31/01 e seis previstas.
final _stageDone1 = _t(
  's1',
  start: DateTime(2026, 10, 24),
  status: TournamentListingStatus.completed,
);
final _stageDone2 = _t(
  's2',
  start: DateTime(2026, 11, 21),
  status: TournamentListingStatus.completed,
);
final _stage3 = _t(
  's3',
  location: 'Arena Central',
  start: DateTime(2027, 1, 31, 8),
);
final _circuit = _league(
  'l1',
  stages: const [
    ['s1'],
    ['s2'],
    ['s3'],
  ],
  planned: 6,
);
final _circuitTournaments = [_stageDone1, _stageDone2, _stage3];

DiscoverySpotlight _build(
  List<DiscoveryTournament> tournaments, {
  List<DiscoveryLeague> leagues = const [],
  List<DiscoveryLeague>? allLeagues,
  List<MyTournamentRegistration> regs = const [],
  DiscoveryListSegment segment = DiscoveryListSegment.all,
  DiscoveryFilters filters = DiscoveryFilters.empty,
  DateTime? now,
  String tournamentQuery = '',
  String leagueQuery = '',
  List<DiscoveryTournament>? allTournaments,
}) =>
    buildDiscoverySpotlight(
      DiscoverySpotlightInput(
        tournaments: tournaments,
        leagues: leagues,
        allLeagues: allLeagues ?? leagues,
        registrations: regs,
        segment: segment,
        filters: filters,
        now: now ?? _now,
        tournamentQuery: tournamentQuery,
        leagueQuery: leagueQuery,
        allTournaments: allTournaments,
      ),
    );

SpotlightItem _item(
  DiscoveryTournament t, {
  List<MyTournamentRegistration> regs = const [],
  DateTime? now,
}) =>
    _build([t], regs: regs, now: now).deck.single;

List<String> _ids(DiscoverySpotlight s) => [for (final i in s.deck) i.id];

void main() {
  group('funil', () {
    test('entrada vazia devolve tudo vazio', () {
      final result = _build(const []);
      expect(result.isEmpty, isTrue);
      expect(result.sections.isEmpty, isTrue);
      expect(result.summaryLabel, '');
    });

    test('etapa fica dentro da liga em Tudo e solta em Torneios', () {
      final pool = [..._circuitTournaments, _t('a')];
      expect(_ids(_build(pool, leagues: [_circuit])), ['t:a', 'l:l1']);
      expect(
        _ids(
          _build(
            pool,
            leagues: [_circuit],
            segment: DiscoveryListSegment.tournaments,
          ),
        ),
        ['t:a', 't:s3', 't:s2', 't:s1'],
      );
      expect(
        _ids(
          _build(
            pool,
            leagues: [_circuit],
            segment: DiscoveryListSegment.leagues,
          ),
        ),
        ['l:l1'],
      );
    });

    test('allLeagues decide o que é etapa mesmo fora do pool de ligas', () {
      final result = _build(
        [_stage3, _t('a')],
        leagues: const [],
        allLeagues: [_circuit],
      );
      expect(_ids(result), ['t:a']);
    });

    test('aplica os filtros, inclusive esporte, a torneios e ligas', () {
      final pool = [
        _t('volei'),
        _t('beach', sport: 'beach_tennis', price: 300),
      ];
      final ladder = _ladder('esc');
      expect(
        _ids(
          _build(
            pool,
            leagues: [ladder],
            filters: const DiscoveryFilters(sports: {'beachtennis'}),
          ),
        ),
        unorderedEquals(['t:beach', 'l:esc']),
      );
      expect(
        _ids(_build(pool, filters: const DiscoveryFilters(priceMax: 150))),
        ['t:volei'],
      );
    });

    test('busca local por nome, arena ou esporte', () {
      final pool = [
        _t('a', name: 'Open de Verão', location: 'Arena Central'),
        _t('b', name: 'Copa Jardim', sport: 'beach_tennis'),
      ];
      expect(_ids(_build(pool, tournamentQuery: 'verão')), ['t:a']);
      expect(_ids(_build(pool, tournamentQuery: 'central')), ['t:a']);
      expect(_ids(_build(pool, tournamentQuery: 'Beach tennis')), ['t:b']);
      expect(_build(pool, tournamentQuery: 'nada disso').isEmpty, isTrue);
    });

    test('busca local de liga', () {
      final ladders = [_ladder('esc')];
      expect(_ids(_build(const [], leagues: ladders, leagueQuery: 'escada')), [
        'l:esc',
      ]);
      expect(
        _build(const [], leagues: ladders, leagueQuery: 'xyz').isEmpty,
        isTrue,
      );
    });

    test('não altera as listas recebidas', () {
      final pool = List<DiscoveryTournament>.unmodifiable([
        _t('b', start: DateTime(2027, 3)),
        _t('a', start: DateTime(2027, 2)),
      ]);
      expect(_ids(_build(pool)), ['t:a', 't:b']);
      expect(pool.map((t) => t.id), ['b', 'a']);
    });
  });

  group('ordem do baralho', () {
    test('do atleta, ao vivo, destaque, resto por data, concluídos', () {
      final result = _build(
        [
          _t('done', status: TournamentListingStatus.completed),
          _t('far', start: DateTime(2027, 3)),
          _t('near', start: DateTime(2027, 1, 5)),
          _t('star', start: DateTime(2027, 2, 20), featured: true),
          _t(
            'live',
            start: DateTime(2026, 12, 21),
            end: DateTime(2026, 12, 23),
            status: TournamentListingStatus.live,
          ),
          _t('mine2', start: DateTime(2027, 5)),
          _t('mine1', start: DateTime(2027, 4)),
          ..._circuitTournaments,
        ],
        leagues: [_circuit],
        regs: [_reg('mine2'), _reg('mine1')],
      );
      expect(_ids(result), [
        't:mine1',
        't:mine2',
        't:live',
        't:star',
        't:near',
        'l:l1',
        't:far',
        't:done',
      ]);
    });

    test('inscrição em etapa puxa a liga para a frente', () {
      final result = _build(
        [_t('near', start: DateTime(2027, 1, 2)), ..._circuitTournaments],
        leagues: [_circuit],
        regs: [_reg('s3')],
      );
      expect(_ids(result), ['l:l1', 't:near']);
    });

    test('torneio inscrito já concluído fica no fim', () {
      final result = _build(
        [_t('old', status: TournamentListingStatus.completed), _t('a')],
        regs: [_reg('old')],
      );
      expect(_ids(result), ['t:a', 't:old']);
    });

    test('duas inscrições no mesmo torneio não duplicam o pôster', () {
      final result = _build(
        [_t('a')],
        regs: [
          _reg('a', id: 'r1'),
          _reg('a', id: 'r2'),
        ],
      );
      expect(_ids(result), ['t:a']);
    });
  });

  group('pôster do torneio', () {
    test('selo segue inscrito > ao vivo > destaque > vazio', () {
      final live = _t(
        'a',
        status: TournamentListingStatus.live,
        featured: true,
      );
      final mine = _item(live, regs: [_reg('a')]);
      expect(
        (mine.badgeLabel, mine.badgeTone),
        ('Inscrito', SpotlightTone.brand),
      );
      final liveItem = _item(live);
      expect(
        (liveItem.badgeLabel, liveItem.badgeTone),
        ('Ao vivo', SpotlightTone.live),
      );
      final star = _item(_t('a', featured: true));
      expect(
        (star.badgeLabel, star.badgeTone),
        ('Destaque', SpotlightTone.neutral),
      );
      expect(_item(_t('a')).badgeLabel, '');
    });

    test('textos de esporte, formato, local e organizador', () {
      final item = _item(
        _t(
          'a',
          categories: const [
            TournamentGenderCat.m,
            TournamentGenderCat.f,
            TournamentGenderCat.mix,
          ],
          managerId: 'org-1',
        ),
      );
      expect(item.eyebrow, 'VÔLEI DE PRAIA');
      expect(item.posterSubtitle, 'Dupla · Masc, Fem, Misto');
      expect(item.placeTitle, 'Arena Jardim');
      expect(item.placeSubtitle, 'Goiânia');
      expect(item.organizerId, 'org-1');
    });

    test('sem esporte nem categoria ainda tem texto', () {
      final item = _item(_t('a', sport: '', categories: const [], city: ''));
      expect(item.eyebrow, 'TORNEIO');
      expect(item.posterSubtitle, 'Dupla');
      expect(item.placeSubtitle, isNull);
    });

    test('status e tom', () {
      const expected = {
        TournamentListingStatus.scheduled: SpotlightTone.muted,
        TournamentListingStatus.open: SpotlightTone.win,
        TournamentListingStatus.bracketsReady: SpotlightTone.brand,
        TournamentListingStatus.almostFull: SpotlightTone.pending,
        TournamentListingStatus.live: SpotlightTone.live,
        TournamentListingStatus.completed: SpotlightTone.muted,
        TournamentListingStatus.ended: SpotlightTone.muted,
      };
      for (final MapEntry(key: status, value: tone) in expected.entries) {
        expect(_item(_t('a', status: status)).statusTone, tone);
      }
      expect(_item(_t('a')).statusLabel, 'Inscrições abertas');
    });

    test('inscrições em breve', () {
      final item = _item(
        _t('a', opensAt: DateTime(2027, 1, 5, 12), spotsLeft: 48),
      );
      expect(item.statusLabel, 'Inscrições em breve');
      expect(item.statusTone, SpotlightTone.muted);
      expect(item.note, 'Abrem em 05/01 às 12:00');
      expect(item.ctaLabel, 'Ver detalhes');
      expect(item.ctaDetail, isNull);
      expect(item.capacity.valueLabel, '48 vagas');
    });
  });

  group('datas', () {
    String? countdown(DateTime start, {DateTime? end, DateTime? now}) => _item(
          _t('a', start: start, end: end),
          now: now,
        ).countdownLabel;

    test('contagem regressiva', () {
      expect(countdown(DateTime(2026, 12, 22, 23)), 'hoje');
      expect(countdown(DateTime(2026, 12, 23, 1)), 'amanhã');
      expect(countdown(DateTime(2027, 1, 17)), 'em 26 dias');
      expect(countdown(DateTime(2026, 12, 20)), isNull);
      expect(
        countdown(DateTime(2026, 12, 21), end: DateTime(2026, 12, 23)),
        'hoje',
      );
    });

    test('vira o ano e usa o dia, não 24 horas', () {
      expect(
        countdown(DateTime(2027, 1, 1), now: DateTime(2026, 12, 31, 23, 59)),
        'amanhã',
      );
    });

    test('meia-noite UTC é o dia do calendário', () {
      final item = _item(_t('a', start: DateTime.utc(2027, 1, 17)));
      expect((item.dateBig, item.countdownLabel), ('17', 'em 26 dias'));
    });

    test('ao vivo conta os jogos, com singular', () {
      SpotlightItem live(int n) => _item(
            _t(
              'a',
              start: DateTime(2026, 12, 22),
              status: TournamentListingStatus.live,
              liveMatches: n,
            ),
          );
      expect(live(1).countdownLabel, '1 jogo ao vivo');
      expect(live(3).countdownLabel, '3 jogos ao vivo');
      expect(live(0).countdownLabel, 'hoje');
    });

    test('concluído não tem contagem', () {
      final item = _item(_t('a', status: TournamentListingStatus.completed));
      expect(item.countdownLabel, isNull);
    });

    test('intervalo no mesmo mês; só o início quando cruza mês ou ano', () {
      String big(DateTime start, DateTime end) =>
          _item(_t('a', start: start, end: end)).dateBig;
      expect(big(DateTime(2027, 1, 17), DateTime(2027, 1, 18)), '17–18');
      expect(big(DateTime(2027, 1, 17, 8), DateTime(2027, 1, 17, 20)), '17');
      expect(big(DateTime(2027, 1, 31), DateTime(2027, 2, 1)), '31');
      expect(big(DateTime(2026, 12, 30), DateTime(2027, 12, 31)), '30');
      expect(_item(_t('a')).dateMonth, 'JAN');
    });
  });

  group('vagas do torneio', () {
    test('total em uma barra quando não há categoria', () {
      final capacity = _item(_t('a')).capacity;
      expect(capacity.label, 'VAGAS');
      expect(capacity.valueLabel, '38/48 duplas');
      expect(capacity.bars.single.fill, closeTo(38 / 48, 0.001));
      expect(capacity.bars.single.title, isNull);
      expect(capacity.moreLabel, isNull);
    });

    test('unidade acompanha o formato', () {
      expect(
        _item(_t('a', format: TournamentFormat.individual)).capacity.valueLabel,
        '38/48 atletas',
      );
      expect(
        _item(
          _t('a', offers: [_offer('Misto', teamSize: 4, left: 10)]),
        ).capacity.valueLabel,
        '6/16 equipes',
      );
    });

    test('tom da barra', () {
      SpotlightTone tone(int left) =>
          _item(_t('a', spotsLeft: left)).capacity.bars.single.tone;
      expect(tone(40), SpotlightTone.win);
      expect(tone(2), SpotlightTone.pending);
      expect(tone(0), SpotlightTone.muted);
    });

    test('até 3 barras por categoria e o resto em moreLabel', () {
      final offers = [
        _offer('Masculino', left: 2, level: 'intermediario_1'),
        _offer('Feminino', left: 4, level: 'Iniciante'),
        _offer('Misto', left: 4),
        _offer('Sub-21'),
        _offer('Master'),
      ];
      final capacity = _item(_t('a', offers: offers)).capacity;
      expect(capacity.label, 'VAGAS POR CATEGORIA');
      // Soma das categorias, não o `spotsLeft` do torneio (que é o menor).
      expect(capacity.valueLabel, '38/80 duplas');
      expect(capacity.bars.map((b) => b.title), ['Masc', 'Fem', 'Misto']);
      expect(capacity.bars.map((b) => b.subtitle), [
        'Intermediário 1',
        'Iniciante',
        null,
      ]);
      expect(capacity.bars.first.valueLabel, '14/16');
      expect(capacity.moreLabel, '+2 categorias');
      expect(
        _item(_t('a', offers: offers.take(4).toList())).capacity.moreLabel,
        '+1 categoria',
      );
    });

    test('títulos repetidos sem nível se distinguem pelo nome', () {
      final bars = _item(
        _t('a', offers: [_offer('Masculino A'), _offer('Masculino B')]),
      ).capacity.bars;
      expect(bars.map((b) => b.subtitle), ['Masculino A', 'Masculino B']);
    });

    test('categoria sem capacidade cai no total, sem inventar divisão', () {
      final capacity = _item(
        _t('a', offers: [_offer('Misto', max: 0, left: 0)], enrolled: 5),
      ).capacity;
      expect(capacity.label, 'VAGAS');
      expect(capacity.valueLabel, '5/48 duplas');
    });

    test('sem capacidade nenhuma não mostra número', () {
      final capacity = _item(_t('a', spotsTotal: 0, spotsLeft: 0)).capacity;
      expect((capacity.valueLabel, capacity.bars.length), ('', 0));
    });

    test('contagem real das inscrições vence o contador do documento', () {
      final t = _t('a', offers: [_offer('Misto')]);
      final capacity = tournamentSpotlightCapacity(
        t,
        now: _now,
        inscriptionCounts: const {'id-Misto': 9},
      );
      expect(capacity.valueLabel, '9/16 duplas');
      expect(capacity.bars.single.valueLabel, '9/16');
    });

    test('concluído mostra os inscritos', () {
      final item = _item(
        _t(
          'a',
          status: TournamentListingStatus.completed,
          spotsTotal: 64,
          enrolled: 64,
        ),
      );
      expect(item.capacity.label, 'INSCRITOS');
      expect(item.capacity.valueLabel, '64 duplas');
      expect(item.capacity.bars, isEmpty);
    });
  });

  group('nota e botão', () {
    test('inscrição mostra a categoria sem gênero gramatical', () {
      final item = _item(
        _t('a'),
        regs: [_reg('a', category: _offer('Fem Intermediário'))],
      );
      expect(item.note, 'Você joga na Fem Intermediário.');
      expect(item.ctaLabel, 'Ver inscrição');
      expect(item.ctaDetail, isNull);
      expect(item.registration?.tournamentId, 'a');
    });

    test('resolve a categoria pelas ofertas do torneio', () {
      final item = _item(
        _t('a', offers: [_offer('Misto Livre')]),
        regs: [_reg('a', categoryId: 'id-Misto Livre')],
      );
      expect(item.note, 'Você joga na Misto Livre.');
    });

    test('junta duas categorias e omite a que não resolve', () {
      expect(
        _item(
          _t('a'),
          regs: [
            _reg('a', id: '1', category: _offer('Fem')),
            _reg('a', id: '2', category: _offer('Misto')),
          ],
        ).note,
        'Você joga na Fem e na Misto.',
      );
      expect(_item(_t('a'), regs: [_reg('a', categoryId: 'x')]).note, isNull);
    });

    test('lista de espera e torneio concluído não dizem "joga"', () {
      expect(
        _item(
          _t('a'),
          regs: [_reg('a', category: _offer('Fem'), waitlist: true)],
        ).note,
        'Você está na lista de espera da Fem.',
      );
      expect(
        _item(
          _t('a', status: TournamentListingStatus.completed),
          regs: [_reg('a', category: _offer('Fem'))],
        ).note,
        'Você jogou na Fem.',
      );
    });

    test('preço só acompanha Inscrever', () {
      SpotlightItem priced(double p) => _item(_t('a', price: p));
      expect(priced(120).ctaLabel, 'Inscrever');
      expect(priced(120).ctaDetail, r'a partir de R$ 120');
      expect(priced(89.9).ctaDetail, r'a partir de R$ 89,90');
      expect(priced(1200).ctaDetail, r'a partir de R$ 1.200');
      expect(priced(0).ctaDetail, 'gratuito');
      final closed = _item(
        _t('a', status: TournamentListingStatus.bracketsReady),
      );
      expect((closed.ctaLabel, closed.ctaDetail), ('Ver detalhes', null));
    });
  });

  group('liga', () {
    SpotlightItem item(
      DiscoveryLeague league,
      List<DiscoveryTournament> pool, {
      List<MyTournamentRegistration> regs = const [],
    }) =>
        _build(
          pool,
          leagues: [league],
          regs: regs,
          segment: DiscoveryListSegment.leagues,
        ).deck.single;

    test('circuito: etapas, próxima data e local', () {
      final l = item(_circuit, _circuitTournaments);
      expect(l.eyebrow, 'LIGA · 2026/27');
      expect(l.posterSubtitle, 'Goiânia · 6 etapas');
      expect(l.capacity.label, 'ETAPAS CONCLUÍDAS');
      expect(l.capacity.valueLabel, '2/6 etapas');
      expect(l.capacity.steps, const [
        SpotlightStepState.done,
        SpotlightStepState.done,
        SpotlightStepState.current,
        SpotlightStepState.upcoming,
        SpotlightStepState.upcoming,
        SpotlightStepState.upcoming,
      ]);
      expect(l.placeTitle, 'Próxima: 3ª etapa');
      expect(l.placeSubtitle, 'Arena Central · Goiânia');
      expect((l.dateBig, l.dateMonth), ('31', 'JAN'));
      expect(l.countdownLabel, 'em 40 dias');
      expect(l.statusLabel, 'Inscrições abertas');
      expect(l.statusTone, SpotlightTone.win);
      expect((l.badgeLabel, l.ctaLabel), ('', 'Ver liga'));
    });

    test('inscrição em etapa', () {
      final l = item(_circuit, _circuitTournaments, regs: [_reg('s3')]);
      expect(l.badgeLabel, 'Inscrito');
      expect(l.note, 'Sua inscrição: 3ª etapa.');
      expect(l.ctaLabel, 'Ver inscrição');
      expect(l.registration?.tournamentId, 's3');
    });

    test('etapa ao vivo', () {
      final live = _t(
        's1',
        start: DateTime(2026, 12, 22),
        status: TournamentListingStatus.live,
        liveMatches: 2,
      );
      final l = item(
        _league(
          'l',
          stages: const [
            ['s1'],
          ],
        ),
        [live],
      );
      expect(l.badgeLabel, 'Ao vivo');
      expect(l.placeTitle, 'Agora: 1ª etapa');
      expect(l.countdownLabel, '2 jogos ao vivo');
      expect(l.posterSubtitle, 'Goiânia · 1 etapa');
      expect(l.capacity.valueLabel, '0/1 etapa');
    });

    test('todas as etapas concluídas', () {
      final l = item(
        _league(
          'l',
          stages: const [
            ['s1'],
          ],
        ),
        [_stageDone1],
      );
      expect(l.statusLabel, 'Concluída');
      expect(l.placeTitle, 'Liga por etapas');
      expect((l.dateBig, l.dateMonth), ('1/1', 'ETAPAS'));
      expect(l.countdownLabel, isNull);
    });

    test('etapa antiga sem torneio conhecido não vira a próxima', () {
      final league = _league(
        'l',
        stages: const [
          ['sumiu'],
          ['s2'],
          ['s3'],
        ],
      );
      final l = item(league, [_stageDone2, _stage3]);
      expect(l.placeTitle, 'Próxima: 3ª etapa');
      expect(l.dateBig, '31');
    });

    test('escada usa a situação gravada na rodada', () {
      final l = item(_ladder('esc'), const []);
      expect(l.statusLabel, 'Inscrições abertas');
      expect(l.posterSubtitle, 'Liga em escada · Goiânia');
      expect(l.capacity.label, 'RODADA ATUAL');
      expect(l.capacity.valueLabel, '3 de 4');
      expect(l.capacity.steps[2], SpotlightStepState.current);
      expect(l.placeTitle, 'Liga em escada');
      expect((l.dateBig, l.dateMonth), ('3/4', 'RODADA'));
      final closed = item(_ladder('esc', open: false), const []);
      expect(closed.statusLabel, 'Liga em escada');
      expect(closed.statusTone, SpotlightTone.muted);
    });

    test('sem etapa nem temporada não quebra', () {
      final l = item(_ladder('esc', states: const []), const []);
      expect(l.capacity.steps, isEmpty);
      expect(l.capacity.valueLabel, '');
      expect((l.dateBig, l.dateMonth), ('', ''));
      final noSeason = item(
        _league(
          'l',
          season: null,
          city: null,
          stages: const [
            ['s3'],
          ],
        ),
        [_stage3],
      );
      expect(noSeason.eyebrow, 'LIGA');
      expect(noSeason.posterSubtitle, '1 etapa');
    });
  });

  group('modo lista', () {
    final fem = _offer('Fem Intermediário');

    test('reparte em seções sem repetir', () {
      final sections = _build(
        [
          _t('mine'),
          _t(
            'live',
            start: DateTime(2026, 12, 22),
            status: TournamentListingStatus.live,
            liveMatches: 3,
          ),
          _t('next', managerId: 'x'),
          _t('done', status: TournamentListingStatus.completed, enrolled: 64),
          ..._circuitTournaments,
        ],
        leagues: [_circuit],
        regs: [
          _reg('mine', category: fem),
          _reg('s3'),
        ],
      ).sections;

      expect(sections.mine.map((m) => m.title), [
        'Torneio mine',
        'Liga Areia Viva · 3ª etapa',
      ]);
      expect(sections.mine.map((m) => m.subtitle), [
        'Fem Intermediário',
        'em 40 dias',
      ]);
      expect(sections.mine.last.league?.id, 'l1');
      expect(sections.live.map((r) => r.id), ['t:live']);
      expect(sections.live.single.trailingLabel, '3 jogos ao vivo');
      expect(sections.live.single.trailingTone, SpotlightTone.live);
      expect(sections.leagues.map((r) => r.id), ['l:l1']);
      expect(sections.upcoming.map((r) => r.id), ['t:next']);
      expect(sections.completed.map((r) => r.id), ['t:done']);
    });

    test('linhas de torneio', () {
      final sections = _build([
        _t('a'),
        _t('soon', opensAt: DateTime(2027, 1, 5, 12)),
        _t('done', status: TournamentListingStatus.completed, enrolled: 64),
      ]).sections;
      final row = sections.upcoming.first;
      expect(row.trailingLabel, r'desde R$ 120');
      expect(row.subtitle, 'Arena Jardim · Goiânia');
      expect(row.fill, closeTo(38 / 48, 0.001));
      expect(row.fillLabel, '38/48');
      final soon = sections.upcoming.last;
      expect(
        (soon.note, soon.fill, soon.trailingLabel),
        ('Abrem em 05/01 às 12:00', null, null),
      );
      final done = sections.completed.single;
      expect(
        (done.note, done.dimmed, done.fill),
        ('64 duplas inscritas', true, null),
      );
    });

    test('concluído sem contagem não afirma que ninguém entrou', () {
      final row = _build([
        _t('a', status: TournamentListingStatus.completed),
      ]).sections.completed.single;
      expect(row.note, isNull);
    });

    test('linha de liga', () {
      final row = _build(
        _circuitTournaments,
        leagues: [_circuit],
      ).sections.leagues.single;
      expect(row.trailingLabel, 'Goiânia');
      expect(row.subtitle, 'Próxima: 3ª etapa em 31 jan');
      expect(row.fillLabel, '2/6');
      expect(row.steps, hasLength(6));
      final ladder = _build(
        const [],
        leagues: [_ladder('esc')],
      ).sections.leagues.single;
      expect(ladder.subtitle, 'Liga em escada · Verão 2027');
      expect((ladder.fillLabel, ladder.dateBig), ('3/4', ''));
    });

    test('linha de liga com inscrição mostra Inscrito', () {
      final row = _build(
        _circuitTournaments,
        leagues: [_circuit],
        regs: [_reg('s3')],
      ).sections.leagues.single;
      expect(
        (row.statusLabel, row.statusTone),
        ('Inscrito', SpotlightTone.brand),
      );
    });

    test('segmentos', () {
      SpotlightListSections of(DiscoveryListSegment segment) => _build(
            [_t('mine'), _t('a'), ..._circuitTournaments],
            leagues: [_circuit],
            regs: [_reg('mine'), _reg('s3')],
            segment: segment,
          ).sections;
      final tournaments = of(DiscoveryListSegment.tournaments);
      expect(tournaments.leagues, isEmpty);
      expect(tournaments.mine, hasLength(2));
      expect(tournaments.completed, hasLength(2));
      final leagues = of(DiscoveryListSegment.leagues);
      expect(leagues.mine.single.tournament?.id, 's3');
      expect(leagues.upcoming, isEmpty);
      expect(leagues.completed, isEmpty);
      expect(leagues.leagues, hasLength(1));
    });

    test('inscrição fora do pool ou terminada não vira card', () {
      final result = _build(
        [_t('old', status: TournamentListingStatus.ended)],
        regs: [_reg('sumiu'), _reg('old')],
      );
      expect(result.sections.mine, isEmpty);
      expect(result.summaryLabel, '');
    });

    test('recorte sem resultado não deixa card órfão', () {
      final result = _build(
        _circuitTournaments,
        leagues: [_circuit],
        regs: [_reg('s3')],
        leagueQuery: 'xyz',
      );
      expect(result.isEmpty, isTrue);
      expect(result.sections.isEmpty, isTrue);
    });
  });

  group('resumo', () {
    final live = _t(
      'live',
      status: TournamentListingStatus.live,
      liveMatches: 3,
    );

    test('soma tudo, ignorando os filtros', () {
      final result = _build(
        [_t('a'), _t('b', status: TournamentListingStatus.almostFull), live],
        regs: [_reg('a'), _reg('b')],
        filters: const DiscoveryFilters(sports: {'padel'}),
      );
      expect(result.isEmpty, isTrue);
      expect(result.summaryLabel, '2 inscrições · 3 jogos ao vivo · 2 abertos');
    });

    test('singular e partes zeradas', () {
      expect(
        _build([_t('a')], regs: [_reg('a')]).summaryLabel,
        '1 inscrição · 1 aberto',
      );
      expect(_build([live]).summaryLabel, '3 jogos ao vivo');
      expect(_build([_t('a', opensAt: DateTime(2027, 1, 5))]).summaryLabel, '');
    });
  });

  group('conjunto completo durante a busca no servidor', () {
    test('régua da liga e resumo não encolhem com o pool', () {
      final result = _build(
        [_stage3],
        leagues: [_circuit],
        allTournaments: [..._circuitTournaments, _t('a'), _t('b')],
        regs: [_reg('a')],
      );
      expect(_ids(result), ['l:l1']);
      expect(result.deck.single.capacity.valueLabel, '2/6 etapas');
      expect(result.sections.leagues.single.fillLabel, '2/6');
      expect(result.summaryLabel, '1 inscrição · 3 abertos');
    });

    test('torneio só do pool continua valendo para a liga', () {
      final result = _build(
        [_stage3],
        leagues: [_circuit],
        allTournaments: [_stageDone1, _stageDone2],
      );
      expect(result.deck.single.dateBig, '31');
    });
  });

  group('spotlightRowWithLiveCounts', () {
    SpotlightRow rowOf(DiscoveryTournament t) {
      final s = _build([t]).sections;
      return [...s.live, ...s.upcoming, ...s.completed].single;
    }

    test('barra 0/48 vira 38/48 e o resto da linha fica', () {
      final row = rowOf(
        _t(
          'a',
          offers: [
            _offer('Masculino', max: 24, left: 24),
            _offer('Feminino', max: 24, left: 24),
          ],
        ),
      );
      expect((row.fillLabel, row.fillTone), ('0/48', SpotlightTone.win));
      final live = spotlightRowWithLiveCounts(row, const {
        'id-Masculino': 20,
        'id-Feminino': 18,
      });
      expect(live.fill, closeTo(38 / 48, 0.001));
      expect(live.fillLabel, '38/48');
      expect(live.fillTone, SpotlightTone.pending);
      expect(
        (live.id, live.title, live.subtitle, live.statusLabel, live.note),
        (row.id, row.title, row.subtitle, row.statusLabel, null),
      );
      expect(
        (live.trailingLabel, live.dateBig, live.dateMonth, live.tournament),
        (row.trailingLabel, row.dateBig, row.dateMonth, row.tournament),
      );
    });

    test('torneio sem categoria usa a soma da contagem viva', () {
      final row = rowOf(_t('a', spotsLeft: 48));
      final live = spotlightRowWithLiveCounts(row, const {'Fem': 5, 'Masc': 7});
      expect(live.fillLabel, '12/48');
    });

    test('concluído sem contagem ganha a nota', () {
      final row = rowOf(
        _t(
          'a',
          status: TournamentListingStatus.completed,
          offers: [_offer('Misto', max: 64, left: 64)],
        ),
      );
      expect(row.note, isNull);
      final live = spotlightRowWithLiveCounts(row, const {'id-Misto': 64});
      expect(live.note, '64 duplas inscritas');
      expect(live.fill, isNull);
      expect(live.dimmed, isTrue);
    });

    test('concluído com contagem viva vazia continua sem nota', () {
      final row = rowOf(_t('a', status: TournamentListingStatus.completed));
      expect(spotlightRowWithLiveCounts(row, const {}).note, isNull);
    });

    test('liga volta idêntica', () {
      final row = _build(
        _circuitTournaments,
        leagues: [_circuit],
      ).sections.leagues.single;
      expect(spotlightRowWithLiveCounts(row, const {'x': 3}), same(row));
    });

    test('nota de abertura não ganha barra', () {
      final row = rowOf(_t('a', opensAt: DateTime(2027, 1, 5, 12)));
      final live = spotlightRowWithLiveCounts(row, const {'Fem': 5});
      expect(live.note, 'Abrem em 05/01 às 12:00');
      expect(live.fill, isNull);
      expect(live.fillLabel, isNull);
    });
  });

  group('opções da folha e da busca', () {
    test('esportes presentes, na ordem do catálogo, sem repetir grafia', () {
      final options = discoverySportOptions(
        tournaments: [
          _t('a', sport: 'beach_tennis'),
          _t('b', sport: 'Vôlei de praia'),
          _t('c'),
          _t('d', sport: ''),
        ],
        leagues: [_ladder('esc')],
      );
      expect(options.map((o) => o.label), ['Vôlei de praia', 'Beach tennis']);
      expect(options.map((o) => o.value), ['beachvolleyball', 'beachtennis']);
      expect(
        discoverySportOptions(tournaments: const [], leagues: const []),
        isEmpty,
      );
    });

    test('os próximos três meses, virando o ano', () {
      final options = discoveryDateShortcuts(DateTime(2026, 12, 31));
      expect(options.map((o) => o.label), ['Janeiro', 'Fevereiro', 'Março']);
      expect(options.first.value, DateTime(2027));
    });

    test('degraus de preço', () {
      List<double> stops(List<double> prices) => discoveryPriceStops([
            for (final (i, p) in prices.indexed) _t('$i', price: p),
          ]);
      expect(stops([]), isEmpty);
      expect(stops([0]), isEmpty);
      expect(stops([0, 87.5, 90]), [90]);
      expect(stops([120, 70, 90, 100, 110, 140]), [90, 100, 120, 140]);
      expect(stops([80, 630]), [100, 700]);
    });

    test('sugestões: esportes e arenas, até 6, sem repetição', () {
      final suggestions = discoverySearchSuggestions(
        tournaments: [
          _t('a', location: 'Arena Jardim'),
          _t('b', location: 'arena jardim '),
          _t('c', location: 'Local a confirmar'),
          for (var i = 0; i < 8; i++) _t('n$i', location: 'Arena $i'),
        ],
        leagues: [_ladder('esc')],
      );
      expect(suggestions, [
        'Vôlei de praia',
        'Beach tennis',
        'Arena Jardim',
        'Arena 0',
        'Arena 1',
        'Arena 2',
      ]);
    });
  });
}
