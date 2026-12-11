import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/auth/active_role_providers.dart';
import 'package:nexago_app/core/observability/analytics_service.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/arenas/domain/arena_list_item.dart';
import 'package:nexago_app/features/athlete/domain/agenda/agenda_widget_snapshot.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/athlete/domain/athlete_shell_providers.dart';
import 'package:nexago_app/features/athlete/domain/favorites_providers.dart';
import 'package:nexago_app/features/athlete/domain/jogar/jogar_hub_badges_provider.dart';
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
  JogarHubBadges badges = const JogarHubBadges(),
  List<ArenaListItem> favorites = const [],
  AthleteProfile? profile,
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
        path: AppRoutes.favoriteArenas,
        name: AppRouteNames.favoriteArenas,
        builder: (_, __) => const Scaffold(body: Text('todas as favoritas')),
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
      athleteProfileProvider.overrideWith((ref) => Stream.value(profile)),
      hasMultipleMobileRolesProvider.overrideWithValue(false),
      analyticsServiceProvider.overrideWithValue(RecordingAnalytics()),
      friendlyMatchConfigProvider.overrideWith(
        (ref) => Stream.value(
          FriendlyMatchConfig(enabled: friendlyMatchEnabled),
        ),
      ),
      friendlyMatchPendingCountProvider.overrideWithValue(pendingCount),
      jogarHubBadgesProvider.overrideWithValue(badges),
      favoriteArenasProvider.overrideWithValue(AsyncValue.data(favorites)),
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

const _goiania = AthleteProfile(
  id: 'me',
  name: 'Atleta',
  sport: '',
  level: '',
  city: 'Goiânia',
);

void main() {
  testWidgets('mostra os quatro jeitos principais, a lista e as favoritas',
      (tester) async {
    await _pumpHub(
      tester,
      badges: const JogarHubBadges(
        courts: '12 arenas',
        tournaments: '2 inscrições abertas',
        clubinho: '3 abertos',
        boraJogar: '2 pendentes',
      ),
    );

    expect(find.text('Jogar'), findsOneWidget);
    for (final key in [
      'jogar-door-courts',
      'jogar-door-clubinho',
      'jogar-door-boraJogar',
      'jogar-door-tournaments',
    ]) {
      expect(find.byKey(Key(key)), findsOneWidget, reason: key);
    }
    for (final badge in [
      '12 arenas',
      '2 inscrições abertas',
      '3 abertos',
      '2 pendentes',
    ]) {
      expect(find.text(badge), findsOneWidget, reason: badge);
    }
    expect(find.text('MAIS JEITOS DE JOGAR'), findsOneWidget);
    expect(find.byKey(const Key('jogar-more-classes')), findsOneWidget);
    expect(find.byKey(const Key('jogar-more-favoriteArenas')), findsNothing);
    expect(find.byKey(const Key('jogar-favorites')), findsOneWidget);
    // Sem nada marcado, o card do próximo jogo some.
    expect(find.byKey(const Key('jogar-next-game')), findsNothing);
  });

  testWidgets('sem dado ao vivo, os cards ficam sem selo', (tester) async {
    await _pumpHub(tester);

    // Todo selo começa pelo número ("12 arenas", "2 pendentes").
    expect(find.textContaining(RegExp(r'^\d')), findsNothing);
  });

  testWidgets('favoritas viram atalhos e o cabeçalho abre a lista toda',
      (tester) async {
    await _pumpHub(
      tester,
      favorites: const [
        ArenaListItem(
          id: 'goyaz',
          name: 'Arena Goyaz',
          locationLabel: 'Goiânia',
          pricePerHourReais: 80,
        ),
      ],
    );

    expect(find.byKey(const Key('jogar-favorite-goyaz')), findsOneWidget);
    expect(find.text('Arena Goyaz'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('jogar-favorites-all')));
    await tester.tap(find.byKey(const Key('jogar-favorites-all')));
    await tester.pumpAndSettle();

    expect(find.text('todas as favoritas'), findsOneWidget);
  });

  testWidgets('sem favoritas, explica como salvar', (tester) async {
    await _pumpHub(tester);

    expect(
      find.text('Toque no coração de uma arena para salvar aqui'),
      findsOneWidget,
    );
  });

  testWidgets('a lupa abre o mapa de quadras', (tester) async {
    final container = await _pumpHub(tester);

    await tester.tap(find.byKey(const Key('jogar-search')));
    await tester.pump();

    expect(container.read(jogarTabViewProvider), JogarTabView.courts);
  });

  testWidgets('com Bora Jogar desligado, Aulas e treinos vira card compacto',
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

  testWidgets('no celular usa os textos curtos e a cidade em cima do título',
      (tester) async {
    await _pumpHub(tester, profile: _goiania);

    expect(find.text('GOIÂNIA'), findsOneWidget);
    expect(find.byKey(const Key('jogar-city')), findsNothing);
    expect(find.text('Entre na lista'), findsOneWidget);
    expect(find.text('Chame atletas'), findsOneWidget);
    expect(find.text('Chaves e competições ativas'), findsOneWidget);
    expect(find.text('Turmas e particulares'), findsOneWidget);
  });

  testWidgets('no tablet usa os textos longos e a cidade numa pílula',
      (tester) async {
    await _pumpHub(
      tester,
      profile: _goiania,
      surfaceSize: const Size(900, 1400),
    );

    expect(find.text('ESCOLHA COMO VOCÊ QUER JOGAR'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('jogar-city')),
        matching: find.text('Goiânia'),
      ),
      findsOneWidget,
    );
    expect(find.text('Jogo aberto: entre na lista e jogue'), findsOneWidget);
    expect(find.text('Chame atletas para uma partida'), findsOneWidget);
    expect(find.text('Chaves e suas competições ativas'), findsOneWidget);
    expect(find.text('Turmas e particulares nas arenas'), findsOneWidget);
  });

  testWidgets('sem cidade no perfil, o título leva o convite', (tester) async {
    await _pumpHub(tester);

    expect(find.text('ESCOLHA COMO VOCÊ QUER JOGAR'), findsOneWidget);
  });

  testWidgets('no tablet os cards formam uma grade 2×2', (tester) async {
    await _pumpHub(tester, surfaceSize: const Size(900, 1400));

    double top(String name) =>
        tester.getTopLeft(find.byKey(Key('jogar-door-$name'))).dy;
    expect(top('courts'), top('tournaments'));
    expect(top('clubinho'), top('boraJogar'));
    expect(top('clubinho'), greaterThan(top('courts')));
    // Mais jeitos de jogar em duas colunas.
    expect(
      tester.getTopLeft(find.byKey(const Key('jogar-more-classes'))).dy,
      tester.getTopLeft(find.byKey(const Key('jogar-more-peladas'))).dy,
    );
  });

  testWidgets('no celular as fotos empilham e os compactos ficam lado a lado',
      (tester) async {
    await _pumpHub(tester);

    double top(String name) =>
        tester.getTopLeft(find.byKey(Key('jogar-door-$name'))).dy;
    expect(top('tournaments'), greaterThan(top('courts')));
    expect(top('clubinho'), greaterThan(top('tournaments')));
    expect(top('clubinho'), top('boraJogar'));
    expect(
      tester.getTopLeft(find.byKey(const Key('jogar-more-peladas'))).dy,
      greaterThan(
        tester.getTopLeft(find.byKey(const Key('jogar-more-classes'))).dy,
      ),
    );
  });
}
