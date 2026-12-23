import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/organizer_public_profile/domain/organizer_public_profile_providers.dart';
import 'package:nexago_app/features/tournaments/data/my_tournament_registrations_repository.dart';
import 'package:nexago_app/features/tournaments/data/tournament_inscriptions_repository.dart';
import 'package:nexago_app/features/tournaments/domain/discovery_spotlight_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/presentation/tournament_discovery_list_page.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/discovery_spotlight/spotlight_list_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/discovery_spotlight/spotlight_poster_card.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/discovery_spotlight/spotlight_skeleton.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/discovery_spotlight/spotlight_stage_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/discovery_spotlight/spotlight_top_bar.dart';

DiscoveryTournament _tournament(
  String id,
  String name, {
  required int inDays,
  TournamentFormat format = TournamentFormat.dupla,
  String location = 'Arena Jardim',
  DateTime? opensAt,
  TournamentListingStatus status = TournamentListingStatus.open,
}) {
  final start = DateUtils.addDaysToDate(DateTime.now(), inDays);
  return DiscoveryTournament(
    id: id,
    name: name,
    location: location,
    city: 'Goiânia',
    dateLabel: '',
    startDate: start,
    endDate: start,
    categories: const [TournamentGenderCat.m],
    format: format,
    priceLabel: r'R$ 120,00',
    priceValue: 120,
    spotsLeft: 10,
    spotsTotal: 32,
    status: status,
    featured: false,
    enrolledCount: 22,
    liveMatchesNow: 0,
    sport: 'beachVolleyball',
    registrationOpensAt: opensAt,
  );
}

final _open = _tournament('t1', 'Open de Verão Areia Viva', inDays: 20);
final _cup = _tournament(
  't2',
  'Copa Pôr do Sol',
  inDays: 30,
  format: TournamentFormat.individual,
  location: 'Arena Central',
);
final _stage = _tournament('t3', 'Terceira Etapa', inDays: 40);

final _finishedStage = _tournament(
  't3',
  'Terceira Etapa',
  inDays: -10,
  status: TournamentListingStatus.completed,
);

const _league = DiscoveryLeague(
  id: 'l1',
  name: 'Liga das Arenas',
  city: 'Goiânia',
  sport: 'beachVolleyball',
  stages: [
    DiscoveryLeagueStage(
      id: 's1',
      name: '1ª etapa',
      order: 1,
      tournamentIds: ['t3'],
    ),
  ],
);

void main() {
  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
    final sora = FontLoader('Sora')
      ..addFont(rootBundle.load('assets/fonts/Sora/Sora-Variable.ttf'));
    final mono = FontLoader('JetBrains Mono')
      ..addFont(
        rootBundle.load('assets/fonts/JetBrainsMono/JetBrainsMono-Bold.ttf'),
      );
    await Future.wait([sora.load(), mono.load()]);
  });

  Future<void> pumpPage(
    WidgetTester tester, {
    List<DiscoveryTournament>? tournaments,
    Stream<List<DiscoveryTournament>>? tournamentStream,
    Stream<List<DiscoveryLeague>>? leagueStream,
    Stream<List<DiscoveryLeague>> Function()? leagueLoader,
    List<DiscoveryTournament> serverHits = const [],
    List<DiscoveryLeague> serverLeagueHits = const [],
    bool searchOpen = false,
    String query = '',
    ThemeData? theme,
    Size size = const Size(390, 844),
    double textScale = 1,
    bool settle = true,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '/lista',
      routes: [
        GoRoute(
          path: '/lista',
          builder: (_, __) => TournamentDiscoveryListPage(
            initialSearchOpen: searchOpen,
            initialQuery: query,
          ),
        ),
        GoRoute(
          path: AppRoutes.tournamentDetail,
          name: AppRouteNames.tournamentDetail,
          builder: (_, state) =>
              Text('torneio ${state.pathParameters['tournamentId']}'),
        ),
        GoRoute(
          path: AppRoutes.leagueDetail,
          name: AppRouteNames.leagueDetail,
          builder: (_, state) =>
              Text('liga ${state.pathParameters['leagueId']}'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          discoveryTournamentsProvider.overrideWith(
            (ref) =>
                tournamentStream ??
                Stream.value(tournaments ?? [_open, _cup, _stage]),
          ),
          discoveryLeaguesProvider.overrideWith(
            (ref) =>
                leagueLoader?.call() ??
                leagueStream ??
                Stream.value(const [_league]),
          ),
          myTournamentRegistrationsProvider.overrideWith(
            (ref) => Stream.value(const []),
          ),
          discoveryTournamentKeywordSearchProvider.overrideWith(
            (ref, query) async => serverHits,
          ),
          discoveryLeagueKeywordSearchProvider.overrideWith(
            (ref, query) async => serverLeagueHits,
          ),
          tournamentCategoryEnrollmentCountsProvider.overrideWith(
            (ref, tournamentId) => Stream.value(const {}),
          ),
          organizerPublicProfileProvider.overrideWith(
            (ref, id) => Stream.value(null),
          ),
        ],
        child: MaterialApp.router(
          theme: theme ?? AppTheme.dark,
          locale: const Locale('pt', 'BR'),
          supportedLocales: const [Locale('pt', 'BR')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
        ),
      ),
    );
    if (settle) await tester.pumpAndSettle();
    await tester.pump();
  }

  SpotlightStageView stage(WidgetTester tester) =>
      tester.widget(find.byType(SpotlightStageView));
  SpotlightTopBar bar(WidgetTester tester) =>
      tester.widget(find.byType(SpotlightTopBar));
  List<String> deck(WidgetTester tester) => [
        for (final item in stage(tester).items) item.id,
      ];

  Future<void> goTo(WidgetTester tester, int index) async {
    stage(tester).onIndexChanged(index);
    await tester.pumpAndSettle();
  }

  Future<void> search(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
  }

  Future<void> filterByIndividual(WidgetTester tester) async {
    await tester.tap(find.bySemanticsLabel(RegExp('^Filtros')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('spotlight-filter-format-individual')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver 1 resultado'));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'abre em pôsteres, no primeiro item, com a etapa dentro da liga',
    (tester) async {
      await pumpPage(tester);

      expect(stage(tester).index, 0);
      expect(deck(tester), unorderedEquals(['t:t1', 't:t2', 'l:l1']));
      expect(find.byType(SpotlightListView), findsNothing);
    },
  );

  testWidgets('trocar o segmento muda o conjunto e volta ao primeiro', (
    tester,
  ) async {
    await pumpPage(tester);
    await goTo(tester, 2);
    expect(stage(tester).index, 2);

    await tester.tap(find.text('Torneios'));
    await tester.pumpAndSettle();
    expect(deck(tester), unorderedEquals(['t:t1', 't:t2', 't:t3']));
    expect(stage(tester).index, 0);

    await tester.tap(find.text('Ligas'));
    await tester.pumpAndSettle();
    expect(deck(tester), ['l:l1']);
  });

  testWidgets('botão redondo leva à lista e volta, sem perder o recorte', (
    tester,
  ) async {
    await pumpPage(tester);
    await tester.tap(find.text('Torneios'));
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Ver em lista'));
    await tester.pumpAndSettle();
    expect(find.byType(SpotlightListView), findsOneWidget);
    expect(find.byType(SpotlightStageView), findsNothing);

    await tester.tap(find.bySemanticsLabel('Ver em pôsteres'));
    await tester.pumpAndSettle();
    expect(bar(tester).segment, DiscoveryListSegment.tournaments);
    expect(deck(tester), hasLength(3));
  });

  testWidgets('a barra ganha fundo quando a lista rola', (tester) async {
    await pumpPage(
      tester,
      tournaments: [
        for (var i = 0; i < 12; i++)
          _tournament('n$i', 'Copa $i', inDays: i + 5),
      ],
    );
    await tester.tap(find.bySemanticsLabel('Ver em lista'));
    await tester.pumpAndSettle();
    expect(bar(tester).solid, isFalse);

    await tester.drag(find.byType(SpotlightListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(bar(tester).solid, isTrue);
  });

  testWidgets('arrastar a seleção da pílula troca o recorte só ao soltar', (
    tester,
  ) async {
    await pumpPage(tester);

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Tudo')),
    );
    await gesture.moveBy(const Offset(20, 0));
    await gesture.moveBy(const Offset(45, 0));
    await tester.pump(const Duration(milliseconds: 400));
    expect(bar(tester).segment, DiscoveryListSegment.all);
    expect(deck(tester), hasLength(3));

    await gesture.up();
    await tester.pumpAndSettle();
    expect(bar(tester).segment, DiscoveryListSegment.tournaments);
    expect(deck(tester), unorderedEquals(['t:t1', 't:t2', 't:t3']));
  });

  testWidgets('trocar o segmento cruza o palco que sai com o que entra', (
    tester,
  ) async {
    await pumpPage(tester);

    await tester.tap(find.text('Ligas'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    final stages = tester
        .widgetList<SpotlightStageView>(find.byType(SpotlightStageView))
        .toList();
    expect(stages, hasLength(2));
    expect(stages.first.items, hasLength(3));
    expect(stages.last.items.single.id, 'l:l1');

    await tester.pumpAndSettle();
    expect(deck(tester), ['l:l1']);
  });

  testWidgets(
    'na lista, trocar o segmento não puxa para o topo a lista que sai',
    (tester) async {
      double offsetOf(Finder list) => tester
          .state<ScrollableState>(
            find.descendant(of: list, matching: find.byType(Scrollable)).first,
          )
          .position
          .pixels;

      await pumpPage(
        tester,
        tournaments: [
          for (var i = 0; i < 12; i++)
            _tournament('n$i', 'Copa $i', inDays: i + 5),
        ],
      );
      await tester.tap(find.bySemanticsLabel('Ver em lista'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(SpotlightListView), const Offset(0, -400));
      await tester.pumpAndSettle();
      final scrolled = offsetOf(find.byType(SpotlightListView));
      expect(scrolled, greaterThan(0));

      await tester.tap(find.text('Torneios'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      final lists = find.byType(SpotlightListView);
      expect(lists, findsNWidgets(2));
      expect(offsetOf(lists.first), scrolled);
      expect(offsetOf(lists.last), 0);
      expect(bar(tester).solid, isFalse);

      await tester.pumpAndSettle();
      expect(find.byType(SpotlightListView), findsOneWidget);
      expect(offsetOf(find.byType(SpotlightListView)), 0);

      // Sozinha de novo, a lista volta a comandar o fundo da barra.
      await tester.drag(find.byType(SpotlightListView), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(bar(tester).solid, isTrue);
    },
  );

  testWidgets('filtro aplicado reduz o conjunto e aparece no selo', (
    tester,
  ) async {
    await pumpPage(tester);
    await goTo(tester, 1);

    await filterByIndividual(tester);

    expect(deck(tester), ['t:t2']);
    expect(stage(tester).index, 0);
    expect(bar(tester).activeFilterCount, 1);
    expect(find.bySemanticsLabel('Filtros, 1 ativo'), findsOneWidget);
  });

  testWidgets('busca filtra, e cancelar devolve tudo', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.bySemanticsLabel('Buscar'));
    await tester.pumpAndSettle();
    expect(bar(tester).suggestions, isNotEmpty);

    await search(tester, 'pôr do sol');
    expect(deck(tester), ['t:t2']);

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(deck(tester), hasLength(3));
    expect(bar(tester).searching, isFalse);
  });

  testWidgets('sugestão preenche a busca, e tocar de novo desfaz', (
    tester,
  ) async {
    await pumpPage(tester);
    await tester.tap(find.bySemanticsLabel('Buscar'));
    await tester.pumpAndSettle();

    bar(tester).onSuggestionTap('Arena Central');
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Arena Central'), findsOneWidget);
    expect(deck(tester), ['t:t2']);

    bar(tester).onSuggestionTap('Arena Central');
    await tester.pumpAndSettle();
    expect(deck(tester), hasLength(3));
  });

  testWidgets('sugestão usa a lista carregada, não o servidor', (tester) async {
    await pumpPage(
      tester,
      serverHits: [_tournament('t9', 'Vôlei de Praia Open', inDays: 9)],
    );
    await tester.tap(find.bySemanticsLabel('Buscar'));
    await tester.pumpAndSettle();

    for (final suggestion in bar(tester).suggestions) {
      bar(tester).onSuggestionTap(suggestion);
      await tester.pumpAndSettle();
      expect(deck(tester), isNot(contains('t:t9')), reason: suggestion);
    }
  });

  testWidgets('resultado do servidor vira o conjunto da busca', (tester) async {
    await pumpPage(
      tester,
      query: 'apelido antigo',
      serverHits: [_tournament('t9', 'Etapa Renomeada', inDays: 9)],
    );

    expect(deck(tester), ['t:t9']);
  });

  testWidgets('busca no servidor não encolhe a régua da liga', (tester) async {
    const league = DiscoveryLeague(
      id: 'l2',
      name: 'Circuito do Cerrado',
      sport: 'beachVolleyball',
      stages: [
        DiscoveryLeagueStage(
          id: 's1',
          name: '1ª etapa',
          order: 1,
          tournamentIds: ['t3'],
        ),
        DiscoveryLeagueStage(
          id: 's2',
          name: '2ª etapa',
          order: 2,
          tournamentIds: ['t1'],
        ),
      ],
    );
    String capacity() => stage(
          tester,
        ).items.singleWhere((item) => item.id == 'l:l2').capacity.valueLabel;

    await pumpPage(
      tester,
      tournaments: [_open, _finishedStage],
      leagueStream: Stream.value(const [league]),
      // O servidor só acha a 2ª etapa; a 1ª, concluída, fica fora do pool.
      serverHits: [_open],
      serverLeagueHits: const [league],
    );
    final before = capacity();
    expect(before, startsWith('1/'));

    await tester.tap(find.bySemanticsLabel('Buscar'));
    await tester.pumpAndSettle();
    await search(tester, 'circuito do cerrado');
    expect(capacity(), before);
  });

  testWidgets('sem resultado mostra o vazio, e limpar restaura', (
    tester,
  ) async {
    await pumpPage(tester);
    await filterByIndividual(tester);
    await tester.tap(find.bySemanticsLabel('Buscar'));
    await tester.pumpAndSettle();
    await search(tester, 'nada parecido');

    expect(find.text('Nenhum torneio encontrado'), findsOneWidget);
    expect(find.text('Nenhum resultado com esses filtros.'), findsOneWidget);

    await tester.tap(find.text('Limpar filtros'));
    await tester.pumpAndSettle();
    expect(deck(tester), hasLength(3));
    expect(bar(tester).activeFilterCount, 0);
    expect(bar(tester).searching, isFalse);
  });

  testWidgets('vazio de ligas sem filtro não oferece limpar', (tester) async {
    await pumpPage(tester, leagueStream: Stream.value(const []));
    await tester.tap(find.text('Ligas'));
    await tester.pumpAndSettle();

    expect(find.text('Nenhuma liga encontrada'), findsOneWidget);
    expect(find.text('Limpar filtros'), findsNothing);
  });

  testWidgets('botão principal abre o detalhe do torneio certo', (
    tester,
  ) async {
    await pumpPage(tester);
    final index = deck(tester).indexOf('t:t2');
    await goTo(tester, index);

    await tester.tap(find.text(stage(tester).items[index].ctaLabel).last);
    await tester.pumpAndSettle();

    expect(find.text('torneio t2'), findsOneWidget);
  });

  testWidgets('liga abre o detalhe da liga', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.text('Ligas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(stage(tester).items.single.ctaLabel).last);
    await tester.pumpAndSettle();

    expect(find.text('liga l1'), findsOneWidget);
  });

  testWidgets('linha da lista abre o torneio', (tester) async {
    await pumpPage(tester, tournaments: [_cup]);
    await tester.tap(find.bySemanticsLabel('Ver em lista'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copa Pôr do Sol'));
    await tester.pumpAndSettle();

    expect(find.text('torneio t2'), findsOneWidget);
  });

  testWidgets('abre já buscando com o texto inicial', (tester) async {
    await pumpPage(tester, searchOpen: true, query: 'pôr do sol');

    expect(find.widgetWithText(TextField, 'pôr do sol'), findsOneWidget);
    expect(bar(tester).searchFocus.hasFocus, isTrue);
    expect(deck(tester), ['t:t2']);
  });

  testWidgets('novo item na frente não tira o atleta do pôster atual', (
    tester,
  ) async {
    final updates = Stream.fromIterable([
      [_open, _cup],
    ]);
    await pumpPage(tester, tournamentStream: updates);
    final index = deck(tester).indexOf('t:t2');
    await goTo(tester, index);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(TournamentDiscoveryListPage)),
    );
    container.updateOverrides([
      discoveryTournamentsProvider.overrideWith(
        (ref) => Stream.value([
          _tournament('t0', 'Copa Relâmpago', inDays: 2),
          _open,
          _cup,
        ]),
      ),
      discoveryLeaguesProvider.overrideWith(
        (ref) => Stream.value(const [_league]),
      ),
      myTournamentRegistrationsProvider.overrideWith(
        (ref) => Stream.value(const []),
      ),
      discoveryTournamentKeywordSearchProvider.overrideWith(
        (ref, query) async => const [],
      ),
      discoveryLeagueKeywordSearchProvider.overrideWith(
        (ref, query) async => const [],
      ),
      tournamentCategoryEnrollmentCountsProvider.overrideWith(
        (ref, tournamentId) => Stream.value(const {}),
      ),
      organizerPublicProfileProvider.overrideWith(
        (ref, id) => Stream.value(null),
      ),
    ]);
    container.invalidate(discoveryTournamentsProvider);
    await tester.pumpAndSettle();

    expect(deck(tester), contains('t:t0'));
    expect(stage(tester).items[stage(tester).index].id, 't:t2');
  });

  testWidgets('falha das ligas mantém os torneios e avisa na lista', (
    tester,
  ) async {
    await pumpPage(
      tester,
      leagueStream: Stream.error(Exception('codigo-interno')),
    );
    expect(deck(tester), contains('t:t1'));

    await tester.tap(find.bySemanticsLabel('Ver em lista'));
    await tester.pumpAndSettle();
    expect(find.text('Não foi possível carregar as ligas.'), findsOneWidget);

    await tester.tap(find.text('Ligas').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('carregar as ligas'), findsOneWidget);
    expect(find.text('Nenhuma liga encontrada'), findsNothing);
    expect(find.textContaining('codigo-interno'), findsNothing);
  });

  testWidgets('falha das ligas avisa no palco, e tentar de novo recarrega', (
    tester,
  ) async {
    var attempts = 0;
    Stream<List<DiscoveryLeague>> leagues() => ++attempts == 1
        ? Stream.error(Exception('codigo-interno'))
        : Stream.value(const [_league]);
    const message = 'Não foi possível carregar as ligas.';

    await pumpPage(tester, leagueLoader: leagues);
    expect(find.text(message), findsOneWidget);
    expect(find.textContaining('codigo-interno'), findsNothing);

    await tester.tap(find.text('Torneios'));
    await tester.pumpAndSettle();
    expect(find.text(message), findsNothing);

    await tester.tap(find.text('Tudo'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Tentar de novo'));
    await tester.tap(find.text('Tentar de novo'));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(find.text(message), findsNothing);
    expect(deck(tester), contains('l:l1'));
  });

  testWidgets('aberturas seguidas: cada uma libera sozinha na sua hora', (
    tester,
  ) async {
    // O relógio de parede não anda com o `pump`; aqui ele passa de verdade.
    final start = DateTime.now();
    await pumpPage(
      tester,
      leagueStream: Stream.value(const []),
      tournaments: [
        _tournament(
          'a',
          'Copa das Dez',
          inDays: 20,
          opensAt: start.add(const Duration(seconds: 3)),
        ),
        _tournament(
          'b',
          'Copa das Onze',
          inDays: 30,
          opensAt: start.add(const Duration(seconds: 5)),
        ),
      ],
    );
    Map<String, String> status() => {
          for (final item in stage(tester).items) item.id: item.statusLabel,
        };
    Future<void> waitUntil(int seconds) async {
      final wait = start
          .add(Duration(seconds: seconds, milliseconds: 100))
          .difference(DateTime.now());
      await tester.runAsync(() => Future<void>.delayed(wait));
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
    }

    final soon = status()['t:a'];
    expect(status()['t:b'], soon);

    await waitUntil(3);
    expect(status()['t:a'], isNot(soon));
    expect(status()['t:b'], soon);

    await waitUntil(5);
    expect(status()['t:b'], isNot(soon));
  });

  testWidgets('o fim da lista sobe por cima do teclado', (tester) async {
    double bottomInset() => tester
        .widget<SpotlightListView>(find.byType(SpotlightListView))
        .bottomInset;
    await pumpPage(tester);
    await tester.tap(find.bySemanticsLabel('Ver em lista'));
    await tester.pumpAndSettle();
    final closed = bottomInset();

    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(bottomInset(), closed + 300);
  });

  testWidgets('as sugestões da busca não cobrem o pôster', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.bySemanticsLabel('Buscar'));
    await tester.pumpAndSettle();

    final barBottom = tester.getRect(find.byType(SpotlightTopBar)).bottom;
    final poster = tester.getRect(find.byType(SpotlightPosterCard).first);
    expect(poster.top, greaterThanOrEqualTo(barBottom - 1));
  });

  testWidgets('erro dos torneios é amigável e oferece tentar de novo', (
    tester,
  ) async {
    await pumpPage(
      tester,
      tournamentStream: Stream.error(Exception('codigo-interno')),
    );

    expect(find.textContaining('carregar os torneios'), findsOneWidget);
    expect(find.textContaining('codigo-interno'), findsNothing);
    expect(find.text('Tentar novamente'), findsOneWidget);
    expect(bar(tester).onOpenFilters, isNull);
  });

  testWidgets('carregando mostra o esqueleto do palco', (tester) async {
    await pumpPage(
      tester,
      tournamentStream: const Stream.empty(),
      settle: false,
      size: const Size(320, 568),
    );
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byType(SpotlightSkeleton), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final light in [false, true]) {
    testWidgets('320x568 com texto 1,3x não estoura (claro: $light)', (
      tester,
    ) async {
      await pumpPage(
        tester,
        theme: light ? AppTheme.light : AppTheme.dark,
        size: const Size(320, 568),
        textScale: 1.3,
        leagueStream: Stream.error(Exception('codigo-interno')),
      );
      expect(find.text('Tentar de novo'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.bySemanticsLabel('Buscar'));
      await tester.pumpAndSettle();
      expect(find.byType(SpotlightStageView), findsOneWidget);
      expect(tester.takeException(), isNull);
      await search(tester, 'nada parecido');
      expect(find.text('Nenhum torneio encontrado'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Ver em lista'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
