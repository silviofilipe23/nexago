import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/domain/tournament_access_providers.dart';
import 'package:nexago_app/features/tournaments/domain/enrolled_album/enrolled_album_logic.dart';
import 'package:nexago_app/features/tournaments/domain/enrolled_album/enrolled_album_providers.dart';
import 'package:nexago_app/features/tournaments/domain/enrolled_album/enrolled_album_view.dart';
import 'package:nexago_app/features/tournaments/presentation/tournament_enrolled_album_page.dart';

import 'enrolled_album_fixtures.dart';

// Apoio dos testes da tela montada: a página com as rotas de verdade em volta e
// o view escolhido pelo teste no lugar das leituras.

const albumPath = '/torneios/t1/atletas-inscritos';

const albumReadyAccess = TournamentAccessState(
  canAccess: true,
  onboardingCompleted: true,
  isProfileComplete: true,
);

/// O que a página mostra; trocar o estado é o stream chegando.
final albumViewSource = StateProvider<AsyncValue<EnrolledAlbumView?>>(
  (ref) => const AsyncLoading(),
);

const _destinations = <String, String>{
  AppRouteNames.athleteProfile: AppRoutes.athleteProfile,
  AppRouteNames.teamProfile: AppRoutes.teamProfile,
  AppRouteNames.tournamentMyRegistration: AppRoutes.tournamentMyRegistration,
  AppRouteNames.tournamentRegistration: AppRoutes.tournamentRegistration,
  AppRouteNames.athleteCompleteProfile: AppRoutes.athleteCompleteProfile,
  AppRouteNames.athleteOnboardingWelcome: AppRoutes.athleteOnboardingWelcome,
};

// Uma instância só: tema recriado a cada `pumpWidget` anima a troca de tema.
final _darkTheme = AppTheme.dark;
final _lightTheme = AppTheme.light;

/// Abre a página por cima de outra (ou direto, como num link). O destino de
/// cada navegação escreve o endereço em que caiu.
Future<void> pumpAlbumPage(
  WidgetTester tester,
  AsyncValue<EnrolledAlbumView?> value, {
  bool pushed = true,
  Brightness brightness = Brightness.dark,
  bool reduceMotion = false,
  TournamentAccessState access = albumReadyAccess,
  List<Override> overrides = const [],
  bool readsRealView = false,
}) async {
  final router = GoRouter(
    initialLocation: pushed ? '/origem' : albumPath,
    routes: [
      GoRoute(path: '/origem', builder: (_, _) => const Text('origem')),
      GoRoute(
        path: AppRoutes.tournamentDiscoveryList,
        builder: (_, _) => const Text('vitrine'),
      ),
      GoRoute(
        path: AppRoutes.tournamentEnrolledAthletes,
        builder: (_, state) => TournamentEnrolledAlbumPage(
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
        albumViewSource.overrideWith((ref) => value),
        if (!readsRealView)
          tournamentEnrolledAlbumViewProvider.overrideWith(
            (ref, id) => ref.watch(albumViewSource),
          ),
        tournamentAccessStateProvider.overrideWithValue(access),
        ...overrides,
      ],
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: brightness == Brightness.dark ? _darkTheme : _lightTheme,
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(disableAnimations: reduceMotion),
          child: AppTextScale(child: child ?? const SizedBox.shrink()),
        ),
      ),
    ),
  );
  if (pushed) router.push(albumPath);
  await settleAlbum(tester);
}

/// Troca o que a página recebe, como uma atualização do stream.
Future<void> sendAlbumView(
  WidgetTester tester,
  AsyncValue<EnrolledAlbumView?> value,
) async {
  ProviderScope.containerOf(
    tester.element(find.byType(TournamentEnrolledAlbumPage)),
  ).read(albumViewSource.notifier).state = value;
  await settleAlbum(tester);
}

/// Em passos: o esqueleto pulsa para sempre.
Future<void> settleAlbum(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

/// A tela do torneio de exemplo sem as inscrições de [withoutRegistrations] e
/// sem as categorias de [withoutCategories].
EnrolledAlbumView albumViewWithout({
  AlbumFixtureViewer viewer = AlbumFixtureViewer.bia,
  Set<String> withoutRegistrations = const {},
  Set<String> withoutCategories = const {},
}) => buildEnrolledAlbumView(
  albumFixtureInput(
    viewer: viewer,
    tournament: albumTournament(
      offers: [
        for (final offer in albumOffers)
          if (!withoutCategories.contains(offer.id)) offer,
      ],
    ),
    rows: [
      for (final row in albumRows)
        if (!withoutRegistrations.contains(row.registrationId) &&
            !withoutCategories.contains(row.inscription['categoryId']))
          row,
    ],
  ),
);

/// Lista escondida pelo organizador e torneio ainda sem categoria.
final albumHiddenView = buildEnrolledAlbumView(
  albumFixtureInput(tournament: albumTournament(enrolledTeamsVisible: false)),
);
final albumNoCategoriesView = buildEnrolledAlbumView(
  albumFixtureInput(
    tournament: albumTournament(offers: const []),
    rows: const [],
  ),
);

/// Guarda o texto que a tela mandou compartilhar.
List<String> captureShares(WidgetTester tester) {
  final shared = <String>[];
  const channel = MethodChannel('dev.fluttercommunity.plus/share');
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(channel, (call) async {
    shared.add((call.arguments as Map)['text'] as String);
    return 'com.exemplo.app';
  });
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  return shared;
}
