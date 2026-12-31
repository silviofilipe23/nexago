import 'dart:io';

import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/onboarding/domain/athlete_onboarding_options.dart';
import 'package:nexago_app/features/athlete/onboarding/domain/athlete_onboarding_providers.dart';
import 'package:nexago_app/features/athlete/onboarding/domain/onboarding_credential_motion.dart';
import 'package:nexago_app/features/athlete/onboarding/presentation/athlete_onboarding_opening_page.dart';
import 'package:nexago_app/features/athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_credential_handle.dart';
import 'package:nexago_app/features/athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_sport_card.dart';

/// Medidas do desenho aprovado.
const openingPhone = Size(390, 844);
const openingSafeArea = FakeViewPadding(top: 59, bottom: 34);

class OpeningHarness {
  OpeningHarness(this.container, this.router, this._signOuts);

  final ProviderContainer container;
  final GoRouter router;
  final List<int> _signOuts;

  int get signOuts => _signOuts.length;
  String get location => router.routerDelegate.currentConfiguration.uri.path;
}

/// Monta as duas rotas da credencial como o app as monta.
Future<OpeningHarness> pumpOpening(
  WidgetTester tester, {
  String location = AppRoutes.athleteOnboardingWelcome,
  String? accountName = 'Marina Duarte',
  String? sport,
  String? level,
  ThemeMode mode = ThemeMode.dark,
  bool reduceMotion = false,
  Size size = openingPhone,
  FakeViewPadding safeArea = openingSafeArea,
  double textScale = 1,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1
    ..padding = safeArea
    ..viewPadding = safeArea;
  tester.platformDispatcher
    ..accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
      disableAnimations: reduceMotion,
    )
    ..textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);

  final firebase = MockFirebaseAuth(
    signedIn: true,
    mockUser: MockUser(uid: 'u1', displayName: accountName ?? ''),
  );
  final signOuts = <int>[];
  final container = ProviderContainer(
    overrides: [
      firebaseAuthProvider.overrideWithValue(firebase),
      appSignOutProvider.overrideWithValue(() async => signOuts.add(1)),
    ],
  );
  addTearDown(container.dispose);
  await container.read(authProvider.future);
  final draft = container.read(athleteOnboardingDraftProvider.notifier);
  if (sport != null) draft.setPrimarySport(sport);
  if (level != null) draft.setLevel(level);

  GoRoute stub(String path, String text) => GoRoute(
        path: path,
        builder: (_, _) => Scaffold(body: Center(child: Text(text))),
      );
  final router = GoRouter(
    initialLocation: location,
    routes: [
      GoRoute(
        path: AppRoutes.athleteOnboardingWelcome,
        pageBuilder: (_, _) =>
            AthleteOnboardingOpeningPage.page(OnboardingOpeningStage.welcome),
      ),
      GoRoute(
        path: AppRoutes.athleteOnboardingPrimarySport,
        pageBuilder: (_, _) => AthleteOnboardingOpeningPage.page(
          OnboardingOpeningStage.primarySport,
        ),
      ),
      stub(AppRoutes.athleteOnboardingLevel, 'nível'),
      stub(AppRoutes.login, 'login'),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: mode,
        routerConfig: router,
        builder: (_, child) =>
            AppTextScale(child: child ?? const SizedBox.shrink()),
      ),
    ),
  );
  return OpeningHarness(container, router, signOuts);
}

/// Avança quadro a quadro, como no aparelho.
Future<void> advance(WidgetTester tester, int ms, {int step = 10}) async {
  for (var t = 0; t < ms; t += step) {
    await tester.pump(Duration(milliseconds: step));
  }
}

OnboardingCredentialMotion motionOf(WidgetTester tester) => tester
    .widget<OnboardingCredentialHandle>(find.byType(OnboardingCredentialHandle))
    .controller
    .motion;

/// Puxa a credencial [distance] para baixo, sem soltar.
Future<TestGesture> pullCredential(WidgetTester tester, double distance) async {
  final gesture = await tester.startGesture(
    tester.getCenter(find.byType(OnboardingCredentialHandle)),
  );
  for (var i = 0; i < 10; i++) {
    await gesture.moveBy(Offset(0, distance / 10));
    await tester.pump(const Duration(milliseconds: 16));
  }
  return gesture;
}

Future<void> loadOpeningFonts() async {
  Future<ByteData> file(String path) async =>
      ByteData.sublistView(await File(path).readAsBytes());
  final loaders = [
    FontLoader('Sora')
      ..addFont(rootBundle.load('assets/fonts/Sora/Sora-Variable.ttf')),
    FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')),
  ];
  // A do sistema, para o texto corrido não sair em quadrados na foto.
  const system = '/System/Library/Fonts/SFNS.ttf';
  if (File(system).existsSync()) {
    for (final family in ['CupertinoSystemText', 'Roboto']) {
      loaders.add(FontLoader(family)..addFont(file(system)));
    }
  }
  await Future.wait([for (final loader in loaders) loader.load()]);
}

/// Decodifica as fotos dos esportes, que no teste não andam com o relógio.
Future<void> loadOpeningPhotos(WidgetTester tester) async {
  final context = tester.element(find.byType(AthleteOnboardingOpeningPage));
  final pixelRatio = MediaQuery.devicePixelRatioOf(context);
  await tester.runAsync(() async {
    for (final option in AthleteOnboardingOptions.sports) {
      final photo = onboardingSportPhoto(option.id, pixelRatio);
      if (photo != null && context.mounted) {
        await precacheImage(photo, context);
      }
    }
  });
}
