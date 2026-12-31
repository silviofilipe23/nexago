import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;
import 'package:nexago_app/core/location/br_locations_data.dart';
import 'package:nexago_app/core/observability/analytics_service.dart';
import 'package:nexago_app/core/router/app_router.dart';
import 'package:nexago_app/features/athlete/data/athlete_profile_repository.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/athlete/onboarding/data/account_photo_fetcher.dart';
import 'package:nexago_app/features/athlete/onboarding/data/twin_account_check_service.dart';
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

/// Monta as quatro rotas da credencial como o app as monta. O envio do perfil
/// passa por [repository]; [prepare] preenche o rascunho.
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
  double keyboard = 0,
  FakeOnboardingRepository? repository,
  void Function(AthleteOnboardingDraftNotifier draft)? prepare,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1
    ..padding = safeArea
    ..viewPadding = safeArea;
  setKeyboard(tester, keyboard);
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
  late final GoRouter router;
  final container = ProviderContainer(
    overrides: [
      firebaseAuthProvider.overrideWithValue(firebase),
      appSignOutProvider.overrideWithValue(() async => signOuts.add(1)),
      goRouterProvider.overrideWith((ref) => router),
      accountPhotoFetcherProvider.overrideWithValue((_) async => null),
      twinAccountCheckServiceProvider.overrideWithValue(_NoTwin()),
      analyticsServiceProvider.overrideWithValue(_FakeAnalytics()),
      athleteProfileProvider.overrideWith((ref) => Stream.value(null)),
      athleteProfileRepositoryProvider
          .overrideWithValue(repository ?? FakeOnboardingRepository()),
    ],
  );
  addTearDown(container.dispose);
  await container.read(authProvider.future);
  final draft = container.read(athleteOnboardingDraftProvider.notifier);
  if (sport != null) draft.setPrimarySport(sport);
  if (level != null) draft.setLevel(level);
  prepare?.call(draft);

  GoRoute stub(String path, String text) => GoRoute(
        path: path,
        builder: (_, _) => Scaffold(body: Center(child: Text(text))),
      );
  router = GoRouter(
    initialLocation: location,
    routes: [
      for (final (path, stage) in const [
        (AppRoutes.athleteOnboardingWelcome, OnboardingOpeningStage.welcome),
        (
          AppRoutes.athleteOnboardingPrimarySport,
          OnboardingOpeningStage.primarySport,
        ),
        (AppRoutes.athleteOnboardingLevel, OnboardingOpeningStage.level),
        (AppRoutes.athleteOnboardingProfile, OnboardingOpeningStage.profile),
      ])
        GoRoute(
          path: path,
          pageBuilder: (_, _) => AthleteOnboardingOpeningPage.page(stage),
        ),
      stub(AppRoutes.login, 'login'),
      stub(AppRoutes.discover, 'início'),
      stub('/convite/abc', 'convite'),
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

void setKeyboard(WidgetTester tester, double height) =>
    tester.view.viewInsets = FakeViewPadding(bottom: height);

/// O perfil preenchido, sem foto.
void fillProfile(AthleteOnboardingDraftNotifier draft) => draft
  ..setName('Marina Duarte')
  ..setPhoneNumber('(62) 99999-8888')
  ..setBirthDate('01/01/2000')
  ..setGender('Feminino')
  ..setUf('GO')
  ..setCity('Goiânia');

/// Uma foto de verdade, com cores que variam.
Uint8List onboardingPhoto() {
  final image = img.Image(width: 160, height: 160);
  for (final p in image) {
    final dx = p.x - 80;
    final face = p.y - 66;
    final body = p.y - 160;
    final isPerson = dx * dx + face * face < 900 ||
        dx * dx * 0.55 + body * body < 2900;
    p
      ..r = isPerson ? 120 - p.y ~/ 3 : 230 - p.y ~/ 3
      ..g = isPerson ? 62 : 150 - p.y ~/ 2
      ..b = isPerson ? 44 : 90;
  }
  return img.encodePng(image);
}

/// Decodifica a foto do rascunho, que no teste não anda com o relógio.
Future<void> loadCredentialPhoto(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 250)),
  );
  await tester.pump();
}

class _NoTwin extends TwinAccountCheckService {
  @override
  Future<PhoneInOtherAccount?> findOtherAccount({
    required String phoneNumber,
    required String birthDate,
  }) async =>
      null;
}

class _FakeAnalytics implements AnalyticsService {
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class _NoFirestore implements FirebaseFirestore {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoFunctions implements FirebaseFunctions {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Guarda o perfil em memória; [upload] e [save] trocam o que acontece.
class FakeOnboardingRepository extends AthleteProfileRepository {
  FakeOnboardingRepository({this.upload, this.save})
      : super(_NoFirestore(), functions: _NoFunctions());

  final Future<String> Function()? upload;
  final Future<void> Function()? save;
  final saved = <AthleteProfile>[];

  @override
  Future<void> grantAthleteRole({Duration? timeout}) async {}

  @override
  Future<String> uploadAvatar({
    required String uid,
    required Uint8List bytes,
    required String contentType,
    Duration? timeout,
  }) =>
      upload?.call() ?? Future.value('https://cdn.test/avatar.jpg');

  @override
  Future<void> saveProfile(AthleteProfile profile) async {
    await save?.call();
    saved.add(profile);
  }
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
  // Fica em cache: num teste de widget a leitura não termina.
  await BrLocationsData.load();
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
