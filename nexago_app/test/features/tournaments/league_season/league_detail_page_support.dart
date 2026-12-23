import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/domain/tournament_access_providers.dart';
import 'package:nexago_app/features/tournaments/domain/league_season/league_season_providers.dart';
import 'package:nexago_app/features/tournaments/domain/league_season/league_season_view.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/presentation/league_detail_page.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/league_season_body.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_rail.dart';

import 'league_season_logic_fixtures.dart';
import 'season_stage_fixtures.dart' show loadSeasonFonts, viewerOffer;

/// Apoio dos testes da página da liga e do corpo dela: as visões vêm das
/// fixtures da lógica; aqui ficam o app em volta, as rotas e as fontes.

/// Fonte real e datas em português. Chamar no `setUpAll`.
Future<void> prepareLeagueTests() async {
  await initializeDateFormatting('pt_BR');
  await loadSeasonFonts();
}

/// iPhone comum: relógio em cima, barra de gesto embaixo.
const phoneInsets = EdgeInsets.only(top: 47, bottom: 34);
const phoneSize = Size(390, 844);
const leaguePath = '/ligas/l';

const accessGranted = TournamentAccessState(
  canAccess: true,
  onboardingCompleted: true,
  isProfileComplete: true,
);

/// Rotas de verdade (caminho e nome); o destino só escreve onde caiu.
const _destinations = <String, String>{
  AppRouteNames.tournamentDetail: AppRoutes.tournamentDetail,
  AppRouteNames.tournamentRegistration: AppRoutes.tournamentRegistration,
  AppRouteNames.tournamentMyRegistration: AppRoutes.tournamentMyRegistration,
  AppRouteNames.tournamentPodium: AppRoutes.tournamentPodium,
  AppRouteNames.teamProfile: AppRoutes.teamProfile,
  AppRouteNames.athleteProfile: AppRoutes.athleteProfile,
  AppRouteNames.organizerPublicProfile: AppRoutes.organizerPublicProfile,
  AppRouteNames.athleteOnboardingWelcome: AppRoutes.athleteOnboardingWelcome,
  AppRouteNames.athleteCompleteProfile: AppRoutes.athleteCompleteProfile,
};

/// A visão que a página lê; o teste troca o valor com a tela aberta.
final seasonSource = StateProvider<AsyncValue<LeagueSeasonView?>>(
  (ref) => const AsyncLoading(),
);

final fixedSources = <Override>[
  leagueSeasonViewProvider.overrideWith((ref, id) => ref.watch(seasonSource)),
  leagueDetailProvider.overrideWith((ref, id) => Stream.value(leagueOf())),
];

/// A página da liga dentro do app, com o que ela lê trocado por valores fixos.
/// [sources] troca as duas leituras de [fixedSources].
Future<ProviderContainer> pumpLeaguePage(
  WidgetTester tester, {
  AsyncValue<LeagueSeasonView?> view = const AsyncLoading(),
  LeagueStageOfferView? offer,
  TournamentAccessState access = accessGranted,
  bool pushed = true,
  Size size = phoneSize,
  Brightness brightness = Brightness.dark,
  List<Override>? sources,
}) async {
  final router = _router(pushed: pushed);
  addTearDown(router.dispose);
  await _pumpApp(
    tester,
    MaterialApp.router(
      debugShowCheckedModeBanner: false,
      theme: _themeOf(brightness),
      routerConfig: router,
      builder: (context, child) => _device(context, child, reduceMotion: true),
    ),
    size: size,
    overrides: [
      seasonSource.overrideWith((ref) => view),
      ...sources ?? fixedSources,
      leagueStageOfferProvider.overrideWith(
        (ref, key) => AsyncData(offer ?? viewerOffer),
      ),
      tournamentAccessStateProvider.overrideWithValue(access),
      authProvider.overrideWith((ref) => Stream.value(null)),
    ],
  );
  if (pushed) unawaited(router.push(leaguePath));
  await settle(tester);
  final context = tester.element(find.byType(MaterialApp));
  return ProviderScope.containerOf(context);
}

GoRouter _router({required bool pushed}) => GoRouter(
  initialLocation: pushed ? '/origem' : leaguePath,
  routes: [
    GoRoute(path: '/origem', builder: (_, _) => const Text('origem')),
    GoRoute(
      path: AppRoutes.tournamentDiscoveryList,
      builder: (_, _) => const Text('vitrine'),
    ),
    GoRoute(
      path: AppRoutes.leagueDetail,
      name: AppRouteNames.leagueDetail,
      builder: (_, state) =>
          LeagueDetailPage(leagueId: state.pathParameters['leagueId']!),
    ),
    for (final MapEntry(key: name, value: path) in _destinations.entries)
      GoRoute(
        path: path,
        name: name,
        builder: (_, state) => Scaffold(body: Text('$name ${state.uri}')),
      ),
  ],
);

/// O corpo sozinho, sem rotas. Os toques vão para [log]; trocar o valor
/// devolvido troca a visão com a tela aberta.
Future<ValueNotifier<LeagueSeasonView>> pumpBody(
  WidgetTester tester, {
  required LeagueSeasonView view,
  List<String>? log,
  AsyncValue<LeagueStageOfferView> Function(Ref ref, LeagueStageOfferKey key)?
  offer,
  Size size = phoneSize,
  Brightness brightness = Brightness.dark,
  double textScale = 1,
  bool reduceMotion = false,
}) async {
  final shown = ValueNotifier(view);
  addTearDown(shown.dispose);
  final callbacks = _loggingCallbacks(log ?? []);
  await _pumpApp(
    tester,
    MaterialApp(
      debugShowCheckedModeBanner: false,
      themeAnimationDuration: Duration.zero,
      theme: _themeOf(brightness),
      builder: (context, child) => _device(
        context,
        child,
        reduceMotion: reduceMotion,
        textScale: textScale,
      ),
      home: Scaffold(
        body: ValueListenableBuilder(
          valueListenable: shown,
          builder: (_, current, _) =>
              LeagueSeasonBody(view: current, callbacks: callbacks),
        ),
      ),
    ),
    size: size,
    overrides: [
      leagueStageOfferProvider.overrideWith(
        (ref, key) => offer?.call(ref, key) ?? AsyncData(viewerOffer),
      ),
    ],
  );
  await settle(tester);
  return shown;
}

LeagueSeasonBodyCallbacks _loggingCallbacks(List<String> log) =>
    LeagueSeasonBodyCallbacks(
      onBack: () => log.add('back'),
      onShare: () => log.add('share'),
      onStageAction: (page, action) =>
          log.add('action:${page.tournamentId}:${action.kind.name}'),
      onOpenTournament: (id) => log.add('tournament:$id'),
      onOpenPodium: (id) => log.add('podium:$id'),
      onOpenTeam: (id) => log.add('team:$id'),
      onOpenProfile: (row) => log.add('profile:${row.id}'),
      onOpenOrganizer: (id) => log.add('organizer:$id'),
    );

ThemeData _themeOf(Brightness brightness) =>
    brightness == Brightness.dark ? AppTheme.dark : AppTheme.light;

Widget _device(
  BuildContext context,
  Widget? child, {
  required bool reduceMotion,
  double textScale = 1,
}) => MediaQuery(
  data: MediaQuery.of(context).copyWith(
    padding: phoneInsets,
    viewPadding: phoneInsets,
    textScaler: TextScaler.linear(textScale),
    disableAnimations: reduceMotion,
  ),
  child: child ?? const SizedBox.shrink(),
);

Future<void> _pumpApp(
  WidgetTester tester,
  Widget app, {
  required Size size,
  required List<Override> overrides,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(key: UniqueKey(), overrides: overrides, child: app),
  );
}

/// Em passos: esqueleto e selo ao vivo pulsam para sempre.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> tapOn(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await settle(tester);
}

/// O ponto [index] do trilho, pelo rótulo dele na visão.
Finder railStop(LeagueSeasonView view, int index) => find.descendant(
  of: find.byType(SeasonRail),
  matching: find.bySemanticsLabel(view.marks[index].semanticLabel),
);

int railIndex(WidgetTester tester) =>
    tester.widget<SeasonRail>(find.byType(SeasonRail)).currentIndex;

Future<void> openRanking(WidgetTester tester, LeagueSeasonView view) =>
    tapOn(tester, find.bySemanticsLabel(view.strip.semanticLabel));

/// Textos que o telefone recebeu para compartilhar.
List<String> captureShares(WidgetTester tester) {
  const channel = MethodChannel('dev.fluttercommunity.plus/share');
  final shared = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(channel, (call) async {
    final arguments = call.arguments;
    if (arguments is Map) shared.add('${arguments['text']}');
    return 'ok';
  });
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  return shared;
}
