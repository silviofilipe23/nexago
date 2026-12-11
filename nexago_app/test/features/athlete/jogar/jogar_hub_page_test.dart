import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/auth/active_role_providers.dart';
import 'package:nexago_app/core/observability/analytics_service.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/domain/agenda/agenda_widget_snapshot.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/athlete/domain/athlete_shell_providers.dart';
import 'package:nexago_app/features/athlete/domain/jogar/jogar_next_game_provider.dart';
import 'package:nexago_app/features/athlete/presentation/jogar/jogar_hub_page.dart';
import 'package:nexago_app/features/friendly_match/domain/friendly_match_models.dart';
import 'package:nexago_app/features/friendly_match/domain/friendly_match_providers.dart';

import '../../../support/recording_analytics.dart';

Future<ProviderContainer> _pumpHub(
  WidgetTester tester, {
  bool friendlyMatchEnabled = true,
  int pendingCount = 0,
  AgendaWidgetEntry? nextGame,
  Size surfaceSize = const Size(430, 1600),
}) async {
  await tester.binding.setSurfaceSize(surfaceSize);
  addTearDown(() => tester.binding.setSurfaceSize(null));

  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => const Scaffold(body: JogarHubPage()),
      ),
      GoRoute(
        path: AppRoutes.clubSessionsDiscovery,
        name: AppRouteNames.clubSessionsDiscovery,
        builder: (_, __) => const Scaffold(body: Text('lista de clubinhos')),
      ),
    ],
  );
  addTearDown(router.dispose);

  final container = ProviderContainer(
    overrides: [
      athleteProfileProvider.overrideWith((ref) => Stream.value(null)),
      hasMultipleMobileRolesProvider.overrideWithValue(false),
      analyticsServiceProvider.overrideWithValue(RecordingAnalytics()),
      friendlyMatchConfigProvider.overrideWith(
        (ref) => Stream.value(
          FriendlyMatchConfig(enabled: friendlyMatchEnabled),
        ),
      ),
      friendlyMatchPendingCountProvider.overrideWithValue(pendingCount),
      jogarNextGameProvider.overrideWithValue(nextGame),
    ],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
    ),
  );
  await tester.pump();
  return container;
}

void main() {
  testWidgets('mostra as quatro portas e a lista de mais jeitos de jogar',
      (tester) async {
    await _pumpHub(tester, pendingCount: 2);

    expect(find.text('Jogar'), findsOneWidget);
    for (final key in [
      'jogar-door-courts',
      'jogar-door-clubinho',
      'jogar-door-boraJogar',
      'jogar-door-tournaments',
    ]) {
      expect(find.byKey(Key(key)), findsOneWidget, reason: key);
    }
    expect(find.text('2 pendentes'), findsOneWidget);
    expect(find.text('Mais jeitos de jogar'), findsOneWidget);
    expect(find.byKey(const Key('jogar-more-classes')), findsOneWidget);
    // Sem nada marcado, o card do próximo jogo some.
    expect(find.byKey(const Key('jogar-next-game')), findsNothing);
  });

  testWidgets('com Bora Jogar desligado, Aulas e treinos vira porta',
      (tester) async {
    await _pumpHub(tester, friendlyMatchEnabled: false);

    expect(find.byKey(const Key('jogar-door-boraJogar')), findsNothing);
    expect(find.byKey(const Key('jogar-door-classes')), findsOneWidget);
    expect(find.byKey(const Key('jogar-more-classes')), findsNothing);
  });

  testWidgets('Reservar quadra troca a aba para o mapa', (tester) async {
    final container = await _pumpHub(tester);

    await tester.tap(find.byKey(const Key('jogar-door-courts')));
    await tester.pump();

    expect(container.read(jogarTabViewProvider), JogarTabView.courts);
  });

  testWidgets('Clubinho abre a lista de clubinhos abertos', (tester) async {
    await _pumpHub(tester);

    await tester.tap(find.byKey(const Key('jogar-door-clubinho')));
    await tester.pumpAndSettle();

    expect(find.text('lista de clubinhos'), findsOneWidget);
  });

  testWidgets('o próximo jogo aparece e leva à Agenda', (tester) async {
    final container = await _pumpHub(
      tester,
      nextGame: AgendaWidgetEntry(
        id: 'b1',
        label: 'Reserva',
        title: 'Arena Maré',
        detail: 'Quadra 2',
        startsAt: DateTime(2026, 12, 12, 9),
        endsAt: DateTime(2026, 12, 12, 10),
        allDay: false,
        color: Colors.blue,
      ),
    );

    expect(find.text('SEU PRÓXIMO JOGO'), findsOneWidget);
    expect(find.text('Arena Maré'), findsOneWidget);
    expect(find.text('Reserva · 9h às 10h'), findsOneWidget);
    expect(find.text('SÁB'), findsOneWidget);

    await tester.tap(find.byKey(const Key('jogar-next-game')));
    await tester.pump();

    expect(
      container.read(athleteShellTabIndexProvider),
      athleteShellAgendaTabIndex,
    );
  });

  testWidgets('no tablet as quatro portas ficam numa linha só', (tester) async {
    await _pumpHub(tester, surfaceSize: const Size(900, 1200));

    final rows = {
      for (final name in ['courts', 'clubinho', 'boraJogar', 'tournaments'])
        tester.getTopLeft(find.byKey(Key('jogar-door-$name'))).dy,
    };
    expect(rows, hasLength(1));
  });

  testWidgets('no celular as portas ficam em duas linhas', (tester) async {
    await _pumpHub(tester);

    final courts =
        tester.getTopLeft(find.byKey(const Key('jogar-door-courts')));
    final clubinho =
        tester.getTopLeft(find.byKey(const Key('jogar-door-clubinho')));
    final tournaments =
        tester.getTopLeft(find.byKey(const Key('jogar-door-tournaments')));
    expect(clubinho.dy, courts.dy);
    expect(tournaments.dy, greaterThan(courts.dy));
  });
}
