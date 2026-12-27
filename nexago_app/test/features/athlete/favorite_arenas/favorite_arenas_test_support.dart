import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/core/ui/toast/app_toast_controller.dart';
import 'package:nexago_app/core/ui/toast/app_toast_host.dart';
import 'package:nexago_app/features/arenas/domain/arena_list_item.dart';
import 'package:nexago_app/features/arenas/domain/arena_search_providers.dart';
import 'package:nexago_app/features/arenas/domain/arena_slot.dart';
import 'package:nexago_app/features/athlete/data/favorites_service.dart';
import 'package:nexago_app/features/athlete/domain/favorites_providers.dart';
import 'package:nexago_app/features/athlete/presentation/athlete_favorite_arenas_page.dart';
import 'package:nexago_app/features/athlete/presentation/favorite_arenas/favorite_arena_card_surface.dart';
import 'package:nexago_app/features/athlete/presentation/favorite_arenas/favorite_arenas_pile.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/arena_search/arena_search_highlight.dart';

/// Datas em português e as fontes reais: a de teste é bem mais larga e
/// acusaria estouro que não existe no aparelho. Chamar no `setUpAll`.
Future<void> setUpFavoriteArenasTests() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('pt_BR');
  final sora = FontLoader('Sora')
    ..addFont(rootBundle.load('assets/fonts/Sora/Sora-Variable.ttf'));
  final mono = FontLoader('JetBrains Mono');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    mono.addFont(
      rootBundle.load('assets/fonts/JetBrainsMono/JetBrainsMono-$weight.ttf'),
    );
  }
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await Future.wait([sora.load(), mono.load(), icons.load()]);
}

/// Tela com as áreas seguras do desenho (54 em cima, 34 embaixo).
void useFavoriteArenasScreen(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double top = 54,
  double bottom = 34,
  double textScale = 1,
}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  final insets = FakeViewPadding(top: top, bottom: bottom);
  tester.view.padding = insets;
  tester.view.viewPadding = insets;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// Um id que cai no verde `#0D1F14` do desenho, para a arena sem capa.
final String greenTintArenaId = [
  for (var i = 0; i < 64; i++) 'cerrado$i',
].firstWhere((id) => arenaSearchTintColor(id) == const Color(0xFF0D1F14));

/// Capa toda branca: a pior foto possível para o texto por cima.
const String whiteCover = 'branca';

ArenaListItem testArena(
  String id,
  String name, {
  String place = 'Brasília, DF',
  List<String> sports = const ['Beach tennis'],
  double rating = 0,
  int reviews = 0,
  double price = 80,
  String? cover,
}) =>
    ArenaListItem(
      id: id,
      name: name,
      locationLabel: place,
      courtTypes: sports,
      ratingAverage: rating,
      reviewsCount: reviews,
      pricePerHourReais: price,
      coverUrl: cover,
    );

/// As seis do desenho, na ordem dele. A capa é o nome do arquivo em
/// `assets/images/sports/`.
final List<ArenaListItem> sixArenas = [
  testArena(
    'beira-lago',
    'Arena Beira Lago',
    place: 'Lago Norte',
    sports: ['Beach tennis', 'Vôlei de praia'],
    rating: 4.8,
    reviews: 132,
    cover: 'beach_tennis',
  ),
  testArena(
    'areia-norte',
    'Areia Norte',
    place: 'Asa Norte',
    sports: ['Beach tennis', 'Futevôlei'],
    rating: 4.6,
    reviews: 87,
    price: 70,
    cover: 'futevolei',
  ),
  testArena(
    'clube-do-sol',
    'Clube do Sol',
    place: 'Lago Sul',
    sports: ['Padel', 'Tênis'],
    rating: 4.9,
    reviews: 211,
    price: 90,
    cover: 'padel',
  ),
  testArena(
    'praia-61',
    'Praia 61',
    place: 'Guará',
    sports: ['Vôlei de praia'],
    rating: 4.5,
    reviews: 54,
    price: 60,
    cover: 'volei_praia',
  ),
  testArena(
    'quadra-central',
    'Quadra Central',
    place: 'Águas Claras',
    sports: ['Tênis'],
    price: 75,
    cover: 'tenis',
  ),
  testArena(
    greenTintArenaId,
    'Arena Cerrado',
    place: 'Sudoeste',
    rating: 4.7,
    reviews: 39,
    price: 65,
  ),
];

/// Doze: as seis e mais seis, com os ids trocados.
final List<ArenaListItem> twelveArenas = [
  ...sixArenas,
  for (final (i, arena) in sixArenas.indexed)
    testArena(
      'extra-$i',
      '${arena.name} ${i + 2}',
      place: arena.locationLabel,
      sports: arena.courtTypes,
      rating: arena.ratingAverage,
      reviews: arena.reviewsCount,
      price: arena.pricePerHourReais,
      cover: arena.coverUrl,
    ),
];

ArenaSearchSlotFilters tonightAt19() {
  final now = DateTime.now();
  return ArenaSearchSlotFilters(
    date: DateTime(now.year, now.month, now.day),
    requestedTime: const TimeOfDay(hour: 19, minute: 0),
  );
}

/// Resultado da busca para [arena]; sem [time], não há vaga no dia.
ArenaSearchResult testResult(
  ArenaListItem arena,
  String? time, {
  String requested = '19:00',
}) =>
    ArenaSearchResult(
      arena: arena,
      selectedSlot: time == null
          ? null
          : ArenaSlot(
              id: '${arena.id}-$time',
              arenaId: arena.id,
              courtId: 'quadra-1',
              date: tonightAt19().dateOnly,
              startTime: time,
              endTime: '22:00',
              rawStatus: 'available',
            ),
      courtName: time == null ? null : 'Quadra 1',
      isExactMatch: time == requested,
      minutesDistance: null,
      displayPricePerHourReais: arena.pricePerHourReais,
    );

/// Os horários da cena "horário" do desenho.
List<ArenaSearchResult> sceneResults() => [
      for (final (i, time)
          in ['19:00', '19:00', '20:00', null, '21:00', '19:30'].indexed)
        testResult(sixArenas[i], time),
    ];

final _favoritesProvider = StateProvider<AsyncValue<List<ArenaListItem>>>(
    (ref) => throw UnimplementedError());

/// Faz o papel do Firestore: anota o que a tela pediu e atualiza a lista.
class FakeFavoritesService implements FavoritesService {
  FakeFavoritesService(this._original);

  final List<ArenaListItem> _original;
  final List<({String arenaId, bool isFavorite})> calls = [];
  late ProviderContainer container;
  bool fails = false;

  @override
  Future<void> toggleFavoriteArena({
    required String userId,
    required String arenaId,
    required bool isFavorite,
  }) async {
    calls.add((arenaId: arenaId, isFavorite: isFavorite));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    if (fails) throw Exception('sem rede');
    final current = container.read(_favoritesProvider).requireValue;
    final kept = {
      for (final arena in current)
        if (!isFavorite || arena.id != arenaId) arena.id,
      if (!isFavorite) arenaId,
    };
    container.read(_favoritesProvider.notifier).state = AsyncValue.data([
      for (final arena in _original)
        if (kept.contains(arena.id)) arena,
    ]);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// Uma instância só: tema recriado a cada `pumpWidget` anima a troca de tema.
final _darkTheme = AppTheme.dark;
final _lightTheme = AppTheme.light;

/// A página inteira, com rotas de mentira para o que ela abre.
class FavoriteArenasHarness {
  FavoriteArenasHarness(this.tester);

  final WidgetTester tester;
  late final FakeFavoritesService service;

  /// Endereços abertos a partir da tela.
  final List<Uri> opened = [];

  Future<void> open({
    List<ArenaListItem>? arenas,
    AsyncValue<List<ArenaListItem>>? state,
    ArenaSearchSlotFilters? filters,
    Future<List<ArenaSearchResult>> Function()? results,
    Brightness brightness = Brightness.dark,
    bool reduceMotion = false,
    bool signedIn = true,
  }) async {
    final list = arenas ?? sixArenas;
    service = FakeFavoritesService(list);
    addTearDown(AppToastController.instance.dismissAll);

    Widget landing(GoRouterState state, String text) {
      opened.add(state.uri);
      return Scaffold(body: Text(text));
    }

    final router = GoRouter(
      initialLocation: '/busca/favoritas',
      routes: [
        GoRoute(
          path: '/busca',
          builder: (_, _) => const Scaffold(body: Text('busca de arenas')),
          routes: [
            GoRoute(
              path: 'favoritas',
              builder: (_, _) =>
                  AthleteFavoriteArenasPage(slotFilters: filters),
            ),
          ],
        ),
        GoRoute(
          path: '/arena/:arenaId',
          name: AppRouteNames.arenaDetail,
          builder: (_, state) => landing(state, 'perfil da arena'),
        ),
        GoRoute(
          path: '/arena/:arenaId/horarios',
          name: AppRouteNames.arenaSlots,
          builder: (_, state) => landing(state, 'horários da arena'),
        ),
      ],
    );
    addTearDown(router.dispose);

    final container = ProviderContainer(
      overrides: [
        authProvider.overrideWith(
          (ref) => Stream.value(signedIn ? MockUser(uid: 'atleta') : null),
        ),
        _favoritesProvider
            .overrideWith((ref) => state ?? AsyncValue.data(list)),
        favoriteArenasProvider.overrideWith(
          (ref) => ref.watch(_favoritesProvider),
        ),
        favoritesServiceProvider.overrideWithValue(service),
        favoriteArenaCoverProvider.overrideWithValue(
          (name) => name == whiteCover
              ? const ColoredBox(color: Colors.white)
              : Image.asset(
                  'assets/images/sports/$name.webp',
                  fit: BoxFit.cover,
                  alignment: favoriteArenaCoverAlignment,
                ),
        ),
        if (filters != null)
          arenaSearchResultsProvider(filters).overrideWith(
            (ref) => results?.call() ?? Future.value(sceneResults()),
          ),
      ],
    );
    addTearDown(container.dispose);
    service.container = container;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: brightness == Brightness.dark ? _darkTheme : _lightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: reduceMotion,
            ),
            // A mesma ordem do `main.dart`: escala do app e, dentro, os avisos.
            child: AppTextScale(
              child: AppToastHost(child: child ?? const SizedBox.shrink()),
            ),
          ),
          routerConfig: router,
        ),
      ),
    );
    await settle();
  }

  /// Sem `pumpAndSettle`: o aviso conta tempo e o carregamento gira para
  /// sempre.
  Future<void> settle([int milliseconds = 1500]) async {
    for (var elapsed = 0; elapsed < milliseconds; elapsed += 16) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  FavoriteArenasPile get pile =>
      tester.widget<FavoriteArenasPile>(find.byType(FavoriteArenasPile));

  Finder card(String id) => find.byKey(ValueKey('favorite-card-$id'));
  Finder body(String id) => find.byKey(Key('favorite-card-body-$id'));
  Finder reserve(String id) => find.byKey(Key('favorite-card-reserve-$id'));
  Finder heart(String id) => find.byKey(Key('favorite-card-remove-$id'));
  Finder get handle => find.byKey(const Key('favorite-arenas-collapse'));

  double topOf(String id) => tester.getTopLeft(card(id)).dy;

  /// Toca na faixa à vista (o meio do cartão fica sob o seguinte).
  Future<void> tapStrip(String id) async {
    await tester.tapAt(tester.getTopLeft(card(id)) + const Offset(120, 34));
    await settle();
  }

  Future<void> tap(Finder finder) async {
    await tester.tap(finder);
    await settle();
  }
}
