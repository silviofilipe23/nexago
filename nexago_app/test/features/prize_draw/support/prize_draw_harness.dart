import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/prize_draw/application/prize_draw_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';

import 'prize_draw_fixtures.dart';

/// Monta [page] num GoRouter com as rotas de destino como marcadores
/// ("ROTA:<nome>") e as dependências do sorteio trocadas por fakes.
Future<void> pumpPrizeDrawScreen(
  WidgetTester tester, {
  required Widget page,
  required FakePrizeDrawRepository repository,
  required FakePrizeDrawService service,
  bool registered = false,
  ThemeData? theme,
  Future<bool> Function(String url)? linkOpener,
  List<Override> extraOverrides = const [],
}) async {
  tester.view.physicalSize = const Size(430, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  Widget marker(String name) => Scaffold(body: Text('ROTA:$name'));
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => page),
      GoRoute(
        path: '/req/:tournamentId/:prizeId',
        name: AppRouteNames.tournamentPrizeDrawRequirements,
        builder: (_, state) =>
            marker('requisitos:${state.pathParameters['prizeId']}'),
      ),
      GoRoute(
        path: '/story/:tournamentId/:prizeId',
        name: AppRouteNames.tournamentPrizeDrawStory,
        builder: (_, state) =>
            marker('story:${state.pathParameters['prizeId']}'),
      ),
      GoRoute(
        path: '/cat/:tournamentId',
        name: AppRouteNames.tournamentCategories,
        builder: (_, _) => marker('categorias'),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        prizeDrawRepositoryProvider.overrideWithValue(repository),
        prizeDrawServiceProvider.overrideWithValue(service),
        prizeDrawUidProvider.overrideWith((ref) => testUid),
        prizeDrawIsRegisteredProvider.overrideWith((ref, id) => registered),
        tournamentDetailProvider.overrideWith((ref, id) => Stream.value(null)),
        prizeDrawLinkOpenerProvider.overrideWithValue(
          linkOpener ?? (_) async => true,
        ),
        ...extraOverrides,
      ],
      child: MaterialApp.router(
        theme: theme ?? AppTheme.dark,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
}
