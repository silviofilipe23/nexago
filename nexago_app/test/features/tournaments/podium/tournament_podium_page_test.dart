import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/domain/podium/tournament_podium_view.dart';
import 'package:nexago_app/features/tournaments/domain/podium/tournament_podium_view_providers.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/presentation/focus/campaign_story_page.dart';
import 'package:nexago_app/features/tournaments/presentation/tournament_podium_page.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_podium/podium_dock.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_podium/podium_skeleton.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_podium/tournament_podium_body.dart';

import 'podium_page_test_support.dart';
import 'podium_panel_test_support.dart';

const _podiumPath = '/torneios/t1/podio';

const _destinations = <String, String>{
  AppRouteNames.publicMatchLive: AppRoutes.publicMatchLive,
  AppRouteNames.teamProfile: AppRoutes.teamProfile,
  AppRouteNames.tournamentVoting: AppRoutes.tournamentVoting,
  AppRouteNames.tournamentCategoryView: AppRoutes.tournamentCategoryView,
};

void main() {
  setUpAll(loadPodiumFonts);

  Future<GoRouter> open(
    WidgetTester tester,
    AsyncValue<PodiumScreenView?>? value, {
    bool pushed = true,
    double width = 390,
    double height = 1400,
    ThemeData? theme,
    List<Override> overrides = const [],
  }) async {
    useScreen(tester, width: width, height: height);
    final router = GoRouter(
      initialLocation: pushed ? '/origem' : _podiumPath,
      routes: [
        GoRoute(path: '/origem', builder: (_, __) => const Text('origem')),
        GoRoute(
          path: AppRoutes.tournamentDiscoveryList,
          builder: (_, __) => const Text('vitrine'),
        ),
        GoRoute(
          path: AppRoutes.tournamentPodium,
          name: AppRouteNames.tournamentPodium,
          builder: (_, state) => TournamentPodiumPage(
            tournamentId: state.pathParameters['tournamentId']!,
          ),
        ),
        for (final MapEntry(key: name, value: path) in _destinations.entries)
          GoRoute(
            path: path,
            name: name,
            builder: (_, state) => Scaffold(body: Text('${state.uri}')),
          ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          if (value != null)
            tournamentPodiumViewProvider.overrideWith((ref, id) => value),
          ...overrides,
        ],
        child: MaterialApp.router(
          theme: theme ?? AppTheme.dark,
          routerConfig: router,
          builder: (_, child) => AppTextScale(child: child!),
        ),
      ),
    );
    if (pushed) router.push(_podiumPath);
    await _settle(tester);
    return router;
  }

  final states = <String, AsyncValue<PodiumScreenView?>>{
    'carregando': const AsyncLoading(),
    'erro': AsyncError(Exception('x'), StackTrace.empty),
    'não encontrado': const AsyncData(null),
    'sem categorias': AsyncData(screenView(categories: const [])),
    'pronta': AsyncData(screenView()),
  };

  testWidgets('carregando mostra a silhueta, sem afirmar nada', (tester) async {
    await open(tester, states['carregando']!);

    expect(find.byType(PodiumSkeleton), findsOneWidget);
    expect(find.bySemanticsLabel('Carregando'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  for (final (name, hiccup) in <(String, AsyncValue<PodiumScreenView?>)>[
    ('carregando', const AsyncLoading()),
    ('erro', AsyncError(Exception('x'), StackTrace.empty)),
  ]) {
    testWidgets('pronta → $name → pronta não perde o lugar de quem lê', (
      tester,
    ) async {
      final source = StateProvider<AsyncValue<PodiumScreenView?>>(
        (ref) => AsyncData(screenView()),
      );
      await open(
        tester,
        null,
        overrides: [
          tournamentPodiumViewProvider.overrideWith(
            (ref, id) => ref.watch(source),
          ),
        ],
      );
      await tester.tap(find.text('Masculino Intermediário'));
      await _settle(tester);
      final body = tester.state(find.byType(TournamentPodiumBody));
      final container = ProviderScope.containerOf(
        tester.element(find.byType(TournamentPodiumPage)),
      );

      for (final next in [hiccup, AsyncData(screenView())]) {
        container.read(source.notifier).state = next;
        await _settle(tester);
        expect(find.byType(PodiumSkeleton), findsNothing);
        expect(tester.state(find.byType(TournamentPodiumBody)), same(body));
        expect(
          tester.widget<PodiumDock>(find.byType(PodiumDock)).selectedCategoryId,
          'masc',
        );
      }

      container.read(source.notifier).state = const AsyncData(null);
      await _settle(tester);
      expect(find.text('Torneio não encontrado'), findsOneWidget);
    });
  }

  testWidgets('erro fala português e tenta de novo', (tester) async {
    var reads = 0;
    await open(
      tester,
      AsyncError(Exception('[cloud_firestore/internal] x'), StackTrace.empty),
      overrides: [
        tournamentDetailProvider.overrideWith((ref, id) {
          reads++;
          return const Stream.empty();
        }),
        tournamentMatchCardsProvider.overrideWith(
          (ref, id) => const Stream.empty(),
        ),
      ],
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(TournamentPodiumPage)),
    );
    final subscription = container.listen(
      tournamentDetailProvider('t1'),
      (_, __) {},
    );
    addTearDown(subscription.close);

    expect(
      find.text(
        'Não foi possível carregar o pódio. Tente de novo em instantes.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('cloud_firestore'), findsNothing);
    expect(reads, 1);
    await tester.tap(find.text('Tentar de novo'));
    await _settle(tester);
    expect(reads, 2);
  });

  testWidgets('torneio inexistente e torneio sem categorias', (tester) async {
    await open(tester, states['não encontrado']!);
    expect(find.text('Torneio não encontrado'), findsOneWidget);
    expect(find.byType(TournamentPodiumBody), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await open(tester, states['sem categorias']!);
    expect(find.text('Este torneio ainda não tem categorias.'), findsOneWidget);
    expect(find.byType(TournamentPodiumBody), findsNothing);
  });

  for (final MapEntry(key: name, value: state) in states.entries) {
    testWidgets('voltar funciona: $name', (tester) async {
      await open(tester, state);
      await tester.tap(_backButton);
      await _settle(tester);
      expect(find.text('origem'), findsOneWidget);
    });
  }

  testWidgets('aberta por link, voltar cai na vitrine', (tester) async {
    await open(tester, states['pronta']!, pushed: false);
    await tester.tap(_backButton);
    await _settle(tester);
    expect(find.text('vitrine'), findsOneWidget);
  });

  for (final (label, uri) in const [
    ('Placar da final', '/torneios/t1/ao-vivo/match-final'),
    ('Quartas', '/torneios/t1/ao-vivo/match-quartas-2'),
    ('Perfil da dupla', '/competir/duplas/team-2'),
    ('Melhor jogadora, eleita por votação', '/torneios/t1/destaque/fem'),
    ('Chave da categoria', '/torneios/t1/categorias/fem'),
  ]) {
    testWidgets('$label abre $uri', (tester) async {
      await open(tester, states['pronta']!);
      await tester.tap(find.text(label));
      await _settle(tester);
      expect(find.text(uri), findsOneWidget);
    });
  }

  testWidgets('compartilhar abre o story da campanha', (tester) async {
    await open(tester, states['pronta']!, height: 844);
    await tester.tap(find.text('Compartilhar meu pódio'));
    await _settle(tester);
    expect(find.byType(CampaignStoryPage), findsOneWidget);
  });

  testWidgets('nenhum estado estoura, nos dois temas', (tester) async {
    for (final theme in [AppTheme.dark, AppTheme.light]) {
      for (final width in const [360.0, 430.0, 820.0]) {
        for (final MapEntry(key: name, value: state) in states.entries) {
          await tester.pumpWidget(const SizedBox());
          await open(tester, state, width: width, height: 700, theme: theme);
          expect(tester.takeException(), isNull, reason: '$name $width');
        }
      }
    }
  });
}

/// O disco da tela tem rótulo; o cabeçalho das subpáginas, só o ícone.
final _backButton = find.byIcon(Icons.arrow_back_rounded);

/// Em passos: o esqueleto pulsa para sempre.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
