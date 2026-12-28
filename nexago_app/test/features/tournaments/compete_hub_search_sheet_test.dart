import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/auth/active_role_providers.dart';
import 'package:nexago_app/core/observability/analytics_service.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/arena/domain/arena_access_provider.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/ranking/domain/ranking_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/presentation/tournament_discovery_page.dart';

import '../../support/recording_analytics.dart';

Future<GoRouter> _pumpHub(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(430, 1400));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  GoRoute stub(String path, String name) => GoRoute(
        path: path,
        name: name,
        builder: (_, state) => Scaffold(body: Text('rota $name ${state.uri}')),
      );

  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const Scaffold(body: TournamentDiscoveryPage()),
      ),
      stub(AppRoutes.tournamentDiscoveryList,
          AppRouteNames.tournamentDiscoveryList),
      stub(AppRoutes.athleteDiscover, AppRouteNames.athleteDiscover),
      stub(AppRoutes.teamDiscover, AppRouteNames.teamDiscover),
      stub(AppRoutes.organizersDirectory, AppRouteNames.organizersDirectory),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        athleteProfileProvider.overrideWith((ref) => Stream.value(null)),
        hasMultipleMobileRolesProvider.overrideWithValue(false),
        arenaPanelAccessProvider.overrideWith((ref) async => false),
        analyticsServiceProvider.overrideWithValue(RecordingAnalytics()),
        discoveryTournamentsProvider.overrideWith(
          (ref) => Stream.value(const []),
        ),
        competeHubUserRankingProvider.overrideWith((ref) => null),
      ],
      child: MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
    ),
  );
  await tester.pump();
  return router;
}

final _dockSearch = find.byKey(const Key('hub-mosaic-search'));

void main() {
  group('busca do Hub', () {
    testWidgets('a doca pergunta o que buscar entre as seções do Hub',
        (tester) async {
      await _pumpHub(tester);

      await tester.tap(_dockSearch);
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('O que você procura?'),
        ),
        findsOneWidget,
      );
      for (final label in ['Atletas', 'Equipes', 'Organizadores']) {
        expect(
          find.descendant(
            of: find.byType(BottomSheet),
            matching: find.text(label),
          ),
          findsOneWidget,
        );
      }
    });

    testWidgets('escolher Atletas abre a busca de atletas', (tester) async {
      await _pumpHub(tester);

      await tester.tap(_dockSearch);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Atletas'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('rota athleteDiscover'), findsOneWidget);
    });

    testWidgets('escolher Torneios abre a lista já com a busca aberta',
        (tester) async {
      await _pumpHub(tester);

      await tester.tap(_dockSearch);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Torneios e ligas'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('rota tournamentDiscoveryList'),
        findsOneWidget,
      );
      expect(find.textContaining('search=1'), findsOneWidget);
    });
  });
}
