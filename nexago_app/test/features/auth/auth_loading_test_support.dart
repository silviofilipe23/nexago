import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/auth/active_role_providers.dart';
import 'package:nexago_app/core/auth/app_mobile_role.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/auth/auth_service.dart';
import 'package:nexago_app/core/auth/post_login_destination.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/core/ui/toast/app_toast_host.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/athlete/onboarding/domain/onboarding_credential_motion.dart';
import 'package:nexago_app/features/athlete/onboarding/presentation/athlete_onboarding_opening_page.dart';
import 'package:nexago_app/features/auth/domain/post_login_bootstrap.dart';
import 'package:nexago_app/features/auth/presentation/auth_loading_page.dart';

/// Um carregamento encenado: cada passo termina no tempo dado (ms); o que não
/// está aqui não termina.
class LoadingScript {
  const LoadingScript({
    this.account,
    this.access,
    this.profile,
    this.failsAt,
    this.timesOutAt,
  });

  /// Rede boa, com os tempos do protótipo.
  static const typical =
      LoadingScript(account: 350, access: 800, profile: 1300);

  final int? account;
  final int? access;
  final int? profile;
  final int? failsAt;
  final int? timesOutAt;

  Future<PostLoginBootstrapResult> run(
    Ref ref,
    AppMobileRole? role,
    PostLoginBootstrapProgress? onProgress,
  ) async {
    var now = 0;
    Future<void> until(int ms) async {
      await Future<void>.delayed(Duration(milliseconds: ms - now));
      now = ms;
    }

    final ends = [account, access, profile];
    for (final step in PostLoginStep.values) {
      onProgress?.call(step, PostLoginStepPhase.started);
      final end = ends[step.index];
      if (end == null) break;
      await until(end);
      if (step == PostLoginStep.access && role != null) {
        ref.read(activeMobileRoleProvider.notifier).setRole(role);
      }
      if (step == PostLoginStep.profile) {
        await ref.read(athleteProfileProvider.future);
      }
      onProgress?.call(step, PostLoginStepPhase.finished);
    }
    if (failsAt case final at?) {
      await until(at);
      return const PostLoginBootstrapResult(
        success: false,
        errorMessage: 'SocketException: rede caiu',
      );
    }
    if (timesOutAt case final at?) {
      await until(at);
      return const PostLoginBootstrapResult(
        success: true,
        errorMessage: 'Alguns dados demoraram; continuando…',
      );
    }
    if (ends.contains(null)) {
      return Completer<PostLoginBootstrapResult>().future;
    }
    return const PostLoginBootstrapResult(success: true);
  }
}

const loadingAthlete = AthleteProfile(
  id: 'u1',
  name: 'Bia Martins',
  nickname: 'Bia',
  city: '',
  level: 'Intermediário 1',
  sport: '',
  onboardingCompleted: true,
);

class CountingAuthService extends AuthService {
  CountingAuthService(super.auth);

  int signOuts = 0;

  @override
  Future<void> signOut() async => signOuts++;
}

class LoadingHarness {
  LoadingHarness(this.container, this.auth, this.router);

  final ProviderContainer container;
  final CountingAuthService auth;
  final GoRouter router;
}

/// Monta a tela com os carregamentos de [scripts], um por tentativa, ou com o
/// [bootstrap] dado.
Future<LoadingHarness> pumpLoadingPage(
  WidgetTester tester, {
  List<LoadingScript> scripts = const [LoadingScript.typical],
  RunPostLoginBootstrap? bootstrap,

  /// A sessão como o aparelho a entrega na abertura; sem isso ela já está
  /// lida quando a tela monta.
  Stream<User?>? session,
  Future<String> Function()? destination,
  String? accountName = 'Bia Martins',
  AppMobileRole? role = AppMobileRole.athlete,
  AthleteProfile? profile = loadingAthlete,
  Stream<AthleteProfile?>? profileStream,
  ThemeMode mode = ThemeMode.dark,
  bool reduceMotion = false,
  Size size = const Size(390, 844),
  FakeViewPadding safeArea = const FakeViewPadding(top: 47, bottom: 34),
  double textScale = 1,
  Widget home = const Scaffold(body: Text('home')),

  /// As boas-vindas de verdade no lugar da página de mentira.
  bool realWelcome = false,
  List<Override> overrides = const [],
  Widget Function(Widget app)? wrap,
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
  final auth = CountingAuthService(firebase);
  var attempt = 0;
  final container = ProviderContainer(
    overrides: [
      ...overrides,
      firebaseAuthProvider.overrideWithValue(firebase),
      authServiceProvider.overrideWithValue(auth),
      if (session != null) authProvider.overrideWith((ref) => session),
      athleteProfileProvider.overrideWith(
        (ref) => profileStream ?? Stream.value(profile),
      ),
      resolvePostLoginDestinationProvider.overrideWithValue(
        destination ?? () async => AppRoutes.discover,
      ),
      runPostLoginBootstrapProvider.overrideWith((ref) {
        if (bootstrap != null) return bootstrap;
        return ({onProgress}) {
          final script = scripts[attempt.clamp(0, scripts.length - 1)];
          attempt++;
          return script.run(ref, role, onProgress);
        };
      }),
    ],
  );
  addTearDown(container.dispose);
  if (session == null) await container.read(authProvider.future);

  GoRoute page(String path, String text) => GoRoute(
        path: path,
        builder: (_, _) => Scaffold(body: Center(child: Text(text))),
      );
  final router = GoRouter(
    initialLocation: AppRoutes.authLoading,
    routes: [
      GoRoute(
        path: AppRoutes.authLoading,
        builder: (_, _) => const AuthLoadingPage(),
      ),
      GoRoute(path: AppRoutes.discover, builder: (_, _) => home),
      if (realWelcome)
        GoRoute(
          path: AppRoutes.athleteOnboardingWelcome,
          pageBuilder: (_, _) => AthleteOnboardingOpeningPage.page(
            OnboardingOpeningStage.welcome,
          ),
        )
      else
        page(AppRoutes.athleteOnboardingWelcome, 'cadastro'),
      page(AppRoutes.login, 'login'),
      page(AppRoutes.organizerHome, 'organizador'),
    ],
  );
  addTearDown(router.dispose);
  final app = MaterialApp.router(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    darkTheme: AppTheme.dark,
    themeMode: mode,
    routerConfig: router,
    builder: (_, child) =>
        AppTextScale(child: AppToastHost(child: child ?? const SizedBox())),
  );
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: wrap?.call(app) ?? app,
    ),
  );
  return LoadingHarness(container, auth, router);
}

/// A espera respira sem parar: avança quadro a quadro, sem `pumpAndSettle`.
Future<void> advance(WidgetTester tester, int ms, {int step = 10}) async {
  for (var t = 0; t < ms; t += step) {
    await tester.pump(Duration(milliseconds: step));
  }
}

/// Desmonta e deixa os prazos pendentes vencerem.
Future<void> unmountLoadingPage(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 30));
}

Future<void> loadLoadingFonts() async {
  final sora = FontLoader('Sora')
    ..addFont(rootBundle.load('assets/fonts/Sora/Sora-Variable.ttf'));
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await Future.wait([sora.load(), icons.load()]);
}
