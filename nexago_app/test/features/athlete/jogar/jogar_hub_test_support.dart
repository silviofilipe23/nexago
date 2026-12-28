import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/arenas/domain/arena_list_item.dart';
import 'package:nexago_app/features/athlete/domain/agenda/agenda_widget_snapshot.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/athlete/domain/favorites_providers.dart';
import 'package:nexago_app/features/athlete/domain/jogar/jogar_hub_badges_provider.dart';
import 'package:nexago_app/features/athlete/domain/jogar/jogar_next_game_provider.dart';
import 'package:nexago_app/features/athlete/presentation/jogar/jogar_hub_page.dart';
import 'package:nexago_app/features/friendly_match/domain/friendly_match_models.dart';
import 'package:nexago_app/features/friendly_match/domain/friendly_match_providers.dart';

/// Hora fixa dos testes: sábado, 16h40.
final jogarTestNow = DateTime(2026, 12, 26, 16, 40);

/// As fontes reais: a de teste é bem mais larga e acusaria quebra e estouro que
/// não existem no aparelho. Chamar no `setUpAll`.
Future<void> setUpJogarHubTests() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final sora = FontLoader('Sora')
    ..addFont(rootBundle.load('assets/fonts/Sora/Sora-Variable.ttf'));
  final mono = FontLoader('JetBrains Mono');
  for (final weight in [
    'Regular',
    'Medium',
    'SemiBold',
    'Bold',
    'ExtraBold',
  ]) {
    mono.addFont(
      rootBundle.load('assets/fonts/JetBrainsMono/JetBrainsMono-$weight.ttf'),
    );
  }
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await Future.wait([sora.load(), mono.load(), icons.load()]);
}

/// Rota de destino que só diz onde o toque caiu.
GoRoute _destination(String path, String name, String text) => GoRoute(
      path: path,
      name: name,
      builder: (_, _) => Scaffold(body: Text(text)),
    );

/// Monta o hub Jogar com dados de teste. [wrap] põe a casca de abas em volta
/// (capturas); [builder] é o do `MaterialApp`.
Future<ProviderContainer> pumpJogarHub(
  WidgetTester tester, {
  bool friendlyMatchEnabled = true,
  AgendaWidgetEntry? nextGame,
  JogarHubBadges badges = const JogarHubBadges(),
  List<ArenaListItem> favorites = const [],
  AthleteProfile? profile,
  Brightness brightness = Brightness.dark,
  Widget Function(Widget hub)? wrap,
  TransitionBuilder? builder,
}) async {
  const hub = JogarHubPage();
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => wrap?.call(hub) ?? const Scaffold(body: hub),
      ),
      _destination(
        AppRoutes.favoriteArenas,
        AppRouteNames.favoriteArenas,
        'todas as favoritas',
      ),
      _destination(
        AppRoutes.clubSessionsDiscovery,
        AppRouteNames.clubSessionsDiscovery,
        'lista de clubinhos',
      ),
      _destination(
        '/teste/bora-jogar',
        AppRouteNames.friendlyMatchHub,
        'hub do bora jogar',
      ),
      _destination(
        '/teste/torneios',
        AppRouteNames.tournamentDiscoveryList,
        'lista de torneios',
      ),
      _destination(
        '/teste/aulas',
        AppRouteNames.classDirectory,
        'lista de aulas',
      ),
      _destination(
        '/teste/espera',
        AppRouteNames.athleteWaitlist,
        'lista de espera aberta',
      ),
      _destination(
        '/teste/arena/:arenaId',
        AppRouteNames.arenaDetail,
        'detalhe da arena',
      ),
      GoRoute(
        path: AppRoutes.mySchedulePlans,
        builder: (_, _) => const Scaffold(body: Text('planos abertos')),
      ),
    ],
  );
  addTearDown(router.dispose);

  final container = ProviderContainer(
    overrides: [
      athleteProfileProvider.overrideWith((ref) => Stream.value(profile)),
      friendlyMatchConfigProvider.overrideWith(
        (ref) => Stream.value(
          FriendlyMatchConfig(enabled: friendlyMatchEnabled),
        ),
      ),
      jogarHubBadgesProvider.overrideWithValue(badges),
      favoriteArenasProvider.overrideWithValue(AsyncValue.data(favorites)),
      jogarNextGameProvider.overrideWithValue(nextGame),
      jogarClockProvider.overrideWithValue(() => jogarTestNow),
    ],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
        routerConfig: router,
        builder: builder,
      ),
    ),
  );
  await tester.pump();
  return container;
}
