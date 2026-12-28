import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/ranking/domain/ranking_providers.dart';
import 'package:nexago_app/features/tournaments/domain/compete_hub_models.dart';
import 'package:nexago_app/features/tournaments/domain/compete_hub_providers.dart';
import 'package:nexago_app/features/tournaments/domain/hub_mosaic/hub_mosaic_tournaments_view.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';

/// Apoio das peças de Torneios e de Ranking. Tudo inventado.

DiscoveryTournament hubTournament(
  String id, {
  String? name,
  String location = 'Arena Praia Norte',
  String city = 'Porto Alegre',
  String dateLabel = '19/12',
  DateTime? start,
  DateTime? end,
  String sport = 'beachVolleyball',
  TournamentListingStatus status = TournamentListingStatus.open,
  int liveMatches = 0,
}) {
  return DiscoveryTournament(
    id: id,
    name: name ?? 'Torneio $id',
    location: location,
    city: city,
    dateLabel: dateLabel,
    startDate: start ?? DateTime(2099, 12, 19),
    endDate: end,
    categories: const [TournamentGenderCat.mix],
    format: TournamentFormat.dupla,
    priceLabel: r'R$ 100',
    priceValue: 100,
    spotsLeft: 6,
    spotsTotal: 20,
    status: status,
    featured: false,
    enrolledCount: 0,
    liveMatchesNow: liveMatches,
    sport: sport,
  );
}

const hubRanking = CompeteHubUserRanking(
  rank: 12,
  seasonLabel: 'TEMPORADA 2026',
  subtitle: '',
  points: 1840,
  tournamentsCount: 6,
  promotionPointsRemaining: 160,
  promotionProgress: 0.6,
);

/// Monta [tile] no tamanho em que ela aparece no Hub, dentro de uma lista
/// vertical, com as rotas de destino trocadas por telas de texto.
Future<ProviderContainer> pumpHubTile(
  WidgetTester tester, {
  required Widget tile,
  double width = 358,
  Brightness brightness = Brightness.dark,
  double textScale = 1,
  bool disableAnimations = false,
  Stream<List<DiscoveryTournament>>? tournaments,
  List<DiscoveryTournament> preview = const [],
  Future<CompeteHubUserRanking?> Function()? ranking,
  ScrollController? listController,
}) async {
  await tester.binding.setSurfaceSize(const Size(390, 844));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  GoRoute stub(String path, String name) => GoRoute(
        path: path,
        name: name,
        builder: (_, state) => Scaffold(body: Text('rota ${state.uri}')),
      );
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(
          body: ListView(
            controller: listController,
            children: [
              Center(child: SizedBox(width: width, child: tile)),
              const SizedBox(height: 1600),
            ],
          ),
        ),
      ),
      stub(
        AppRoutes.tournamentDiscoveryList,
        AppRouteNames.tournamentDiscoveryList,
      ),
      stub(AppRoutes.tournamentDetail, AppRouteNames.tournamentDetail),
      stub(AppRoutes.myTournaments, AppRouteNames.myTournaments),
      stub(AppRoutes.athleteRanking, AppRouteNames.athleteRanking),
      stub(AppRoutes.athleteHowItWorks, AppRouteNames.athleteHowItWorks),
    ],
  );
  addTearDown(router.dispose);

  final container = ProviderContainer(
    overrides: [
      discoveryTournamentsProvider.overrideWith(
        (ref) => tournaments ?? Stream.value(const []),
      ),
      competeHubTournamentPreviewProvider.overrideWith((ref) => preview),
      competeHubUserRankingProvider.overrideWith(
        (ref) => ranking == null ? Future.value() : ranking(),
      ),
      rankingSeasonYearProvider.overrideWithValue(2026),
    ],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      // Montar de novo no mesmo teste troca de container: a árvore recomeça.
      key: UniqueKey(),
      container: container,
      child: MaterialApp.router(
        theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            disableAnimations: disableAnimations,
          ),
          child: child ?? const SizedBox.shrink(),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
  return container;
}

HubMosaicTournamentItem hubItem(DiscoveryTournament t) =>
    HubMosaicTournamentItem.from(t, now: DateTime(2026, 12, 19));
