import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/raffle/application/raffle_providers.dart';

import 'raffle_fixtures.dart';

/// Monta [page] num GoRouter com as rotas de destino como marcadores
/// ("ROTA:<nome>") e as dependências do sorteio trocadas por fakes.
Future<void> pumpRaffleScreen(
  WidgetTester tester, {
  required Widget page,
  required FakeRaffleRepository repository,
  required FakeRaffleService service,
  List<String>? openedLinks,
}) async {
  tester.view.physicalSize = const Size(430, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  Widget marker(String name) => Scaffold(body: Text('ROTA:$name'));
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => page),
      GoRoute(
        path: '/perfil',
        name: AppRouteNames.athleteProfileEdit,
        builder: (_, _) => marker('perfil'),
      ),
      GoRoute(
        path: '/notificacoes',
        name: AppRouteNames.athleteNotificationSettings,
        builder: (_, _) => marker('notificacoes'),
      ),
      GoRoute(
        path: '/sorteio/:raffleId',
        name: AppRouteNames.raffleDetail,
        builder: (_, state) =>
            marker('sorteio:${state.pathParameters['raffleId']}'),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        raffleRepositoryProvider.overrideWithValue(repository),
        raffleServiceProvider.overrideWithValue(service),
        raffleUidProvider.overrideWith((ref) => testUid),
        raffleClockProvider.overrideWithValue(() => testNow),
        raffleLinkOpenerProvider.overrideWithValue((url) async {
          openedLinks?.add(url);
          return true;
        }),
      ],
      child: MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}
