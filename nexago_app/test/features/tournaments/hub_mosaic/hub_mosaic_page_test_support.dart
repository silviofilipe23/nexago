import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/auth/active_role_providers.dart';
import 'package:nexago_app/core/auth/app_mobile_role.dart';
import 'package:nexago_app/core/layout/nexa_bottom_nav_bar.dart';
import 'package:nexago_app/core/layout/nexa_native_liquid_glass.dart';
import 'package:nexago_app/core/layout/nexa_shell_scaffold.dart';
import 'package:nexago_app/core/observability/analytics_service.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/arena/domain/arena_access_provider.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/athlete/domain/tournament_access_providers.dart';
import 'package:nexago_app/features/ranking/domain/ranking_providers.dart';
import 'package:nexago_app/features/tournaments/domain/compete_hub_models.dart';
import 'package:nexago_app/features/tournaments/domain/compete_hub_providers.dart';
import 'package:nexago_app/features/tournaments/domain/hub_mosaic/hub_mosaic_extras.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/presentation/tournament_discovery_page.dart';

import '../../../support/recording_analytics.dart';

/// A página inteira do Hub dentro da casca com a barra de abas de verdade,
/// num iPhone de 390×844. Dados inventados.

const hubAccessGranted = TournamentAccessState(
  canAccess: true,
  onboardingCompleted: true,
  isProfileComplete: true,
);

const hubAllExtras = HubMosaicExtra.values;

void useHubScreen(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double top = 47,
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

const _navItems = [
  NexaBottomNavItem(label: 'Início', icon: Icons.home_outlined),
  NexaBottomNavItem(label: 'Agenda', icon: Icons.calendar_today_outlined),
  NexaBottomNavItem(label: 'Jogar', icon: Icons.stadium_outlined),
  NexaBottomNavItem(label: 'Hub', icon: Icons.emoji_events_outlined),
  NexaBottomNavItem(label: 'Comunidade', icon: Icons.diversity_2_outlined),
];

class _FixedRole extends ActiveMobileRoleNotifier {
  _FixedRole(this.role);

  final AppMobileRole role;

  @override
  AppMobileRole? build() => role;
}

/// Avança o relógio quadro a quadro por um tempo fixo: o bastante para a
/// rolagem, as folhas e o menu assentarem.
Future<void> settleHub(WidgetTester tester, [int milliseconds = 900]) async {
  for (var elapsed = 0; elapsed < milliseconds; elapsed += 50) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

final _darkTheme = AppTheme.dark;
final _lightTheme = AppTheme.light;

Future<GoRouter> pumpHubPage(
  WidgetTester tester, {
  TournamentAccessState access = hubAccessGranted,
  List<HubMosaicExtra> extras = hubAllExtras,
  List<DiscoveryTournament> tournaments = const [],
  CompeteHubUserRanking? ranking,
  Brightness brightness = Brightness.dark,
  bool disableAnimations = false,
  bool arenaPanel = false,
  List<Override> overrides = const [],
}) async {
  GoRoute stub(String path, [String? name]) => GoRoute(
        path: path,
        name: name,
        builder: (_, state) => Scaffold(body: Text('rota ${state.uri}')),
      );
  final router = GoRouter(
    observers: [NexaPopupRouteObserver()],
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => NexaShellScaffold(
          extendBody: true,
          body: const TournamentDiscoveryPage(),
          bottomNavigationBar: NexaBottomNavBar(
            items: _navItems,
            currentIndex: 3,
            onTap: (_) {},
          ),
        ),
      ),
      stub(
        AppRoutes.tournamentDiscoveryList,
        AppRouteNames.tournamentDiscoveryList,
      ),
      stub(AppRoutes.athleteRanking, AppRouteNames.athleteRanking),
      stub(AppRoutes.athleteDiscover, AppRouteNames.athleteDiscover),
      stub(AppRoutes.teamDiscover, AppRouteNames.teamDiscover),
      stub(AppRoutes.organizersDirectory, AppRouteNames.organizersDirectory),
      stub(AppRoutes.classDirectory, AppRouteNames.classDirectory),
      stub(AppRoutes.blog, AppRouteNames.blog),
      stub(AppRoutes.athleteOnboardingWelcome),
      stub(
        AppRoutes.athleteCompleteProfile,
        AppRouteNames.athleteCompleteProfile,
      ),
      stub(AppRoutes.arenaDashboard),
    ],
  );
  addTearDown(router.dispose);
  // É global: um menu deixado aberto num teste contaria no seguinte.
  addTearDown(() => nexaPopupRouteDepth.value = 0);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        athleteProfileProvider.overrideWith((ref) => Stream.value(null)),
        tournamentAccessStateProvider.overrideWith((ref) => access),
        hasMultipleMobileRolesProvider.overrideWithValue(false),
        arenaPanelAccessProvider.overrideWith((ref) async => arenaPanel),
        activeMobileRoleProvider.overrideWith(
          () => _FixedRole(
            arenaPanel ? AppMobileRole.arena : AppMobileRole.athlete,
          ),
        ),
        analyticsServiceProvider.overrideWithValue(RecordingAnalytics()),
        hubMosaicVisibleExtrasProvider.overrideWith((ref) => extras),
        discoveryTournamentsProvider.overrideWith(
          (ref) => Stream.value(tournaments),
        ),
        competeHubTournamentPreviewProvider.overrideWith((ref) => tournaments),
        competeHubUserRankingProvider.overrideWith((ref) async => ranking),
        rankingSeasonYearProvider.overrideWithValue(2026),
        ...overrides,
      ],
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: brightness == Brightness.dark ? _darkTheme : _lightTheme,
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: disableAnimations,
          ),
          child: AppTextScale(child: child ?? const SizedBox.shrink()),
        ),
      ),
    ),
  );
  for (var i = 0; i < 5; i++) {
    await tester.pump();
  }
  return router;
}
