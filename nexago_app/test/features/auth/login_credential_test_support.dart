import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/auth/app_mobile_role.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/auth/auth_service.dart';
import 'package:nexago_app/core/auth/post_login_destination.dart';
import 'package:nexago_app/core/observability/analytics_service.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_text_scaler.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/auth/domain/login_credential_motion.dart';
import 'package:nexago_app/features/auth/domain/post_login_bootstrap.dart';
import 'package:nexago_app/features/auth/login_page.dart';
import 'package:nexago_app/features/auth/presentation/auth_loading_page.dart';
import 'package:nexago_app/features/auth/presentation/widgets/credential/credential_grip.dart';
import 'package:nexago_app/features/auth/presentation/widgets/login_credential/login_backdrop.dart';
import 'package:nexago_app/features/auth/presentation/widgets/login_credential/login_credential_arrival.dart';
import 'package:nexago_app/features/auth/presentation/widgets/login_credential/login_credential_fields.dart';
import 'package:nexago_app/features/auth/presentation/widgets/login_credential/login_credential_painter.dart';

import 'auth_loading_test_support.dart';

/// Medidas do desenho aprovado.
const loginPhone = Size(390, 844);
const loginSafeArea = FakeViewPadding(top: 59, bottom: 34);
const double loginKeyboard = 336;

/// O login já desistiu de esperar o router.
final int loginGivesUpMs = kLoginArrivalPatience.inMilliseconds + 400;

/// O login respondido por [onPassword] e [onGoogle]; sem eles, entra.
class FakeLoginService extends AuthService {
  FakeLoginService(this.firebase, {this.onPassword, this.onGoogle})
      : super(firebase);

  final MockFirebaseAuth firebase;
  Future<UserCredential> Function()? onPassword;
  Future<UserCredential?> Function()? onGoogle;
  final List<(String, String)> sent = [];
  int googleCalls = 0;

  Future<UserCredential> enter() => firebase.signInWithEmailAndPassword(
        email: 'bia@email.com',
        password: 'segredo',
      );

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) {
    sent.add((email, password));
    return onPassword?.call() ?? enter();
  }

  @override
  Future<UserCredential?> signInWithGoogle() {
    googleCalls++;
    return onGoogle?.call() ?? enter();
  }
}

class RecordingAnalytics implements AnalyticsService {
  final List<String> logins = [];

  @override
  Future<void> logLogin(String method) async => logins.add(method);

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class LoginHarness {
  LoginHarness(this.auth, this.analytics, this.router);

  final FakeLoginService auth;
  final RecordingAnalytics analytics;
  final GoRouter router;

  String get location => router.routerDelegate.currentConfiguration.uri.path;
}

Future<Never> Function() refusing(String code, [String? message]) =>
    () async => throw FirebaseAuthException(code: code, message: message);

/// Monta o login com as rotas em volta dele. Quem sai do login quando a sessão
/// abre é o redirect, como no app.
Future<LoginHarness> pumpLogin(
  WidgetTester tester, {
  Future<UserCredential> Function()? onPassword,
  Future<UserCredential?> Function()? onGoogle,
  ThemeMode mode = ThemeMode.dark,
  bool reduceMotion = false,
  Size size = loginPhone,
  FakeViewPadding safeArea = loginSafeArea,
  double textScale = 1,
  LoadingScript script = LoadingScript.typical,

  /// O router fica no login mesmo com a sessão aberta.
  bool staysOnLogin = false,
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
    mockUser: MockUser(uid: 'u1', displayName: 'Bia Martins'),
  );
  final auth = FakeLoginService(
    firebase,
    onPassword: onPassword,
    onGoogle: onGoogle,
  );
  final analytics = RecordingAnalytics();
  final container = ProviderContainer(
    overrides: [
      firebaseAuthProvider.overrideWithValue(firebase),
      authServiceProvider.overrideWithValue(auth),
      analyticsServiceProvider.overrideWithValue(analytics),
      athleteProfileProvider.overrideWith(
        (ref) => Stream.value(loadingAthlete),
      ),
      resolvePostLoginDestinationProvider.overrideWithValue(
        () async => AppRoutes.discover,
      ),
      runPostLoginBootstrapProvider.overrideWith(
        (ref) => ({onProgress}) =>
            script.run(ref, AppMobileRole.athlete, onProgress),
      ),
    ],
  );
  addTearDown(container.dispose);
  await container.read(authProvider.future);

  final session = ValueNotifier<bool>(false);
  addTearDown(session.dispose);
  container.listen(
    authProvider,
    (_, next) => session.value = next.valueOrNull != null,
  );

  GoRoute stub(String path, String text) => GoRoute(
        path: path,
        builder: (_, _) => Scaffold(body: Center(child: Text(text))),
      );
  final router = GoRouter(
    initialLocation: AppRoutes.login,
    refreshListenable: session,
    // Assíncrono como o do app, que lê o token antes de decidir.
    redirect: (_, state) async {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return session.value && !staysOnLogin && state.uri.path == AppRoutes.login
          ? AppRoutes.authLoading
          : null;
    },
    routes: [
      GoRoute(path: AppRoutes.login, builder: (_, _) => const LoginPage()),
      GoRoute(
        path: AppRoutes.authLoading,
        pageBuilder: (_, state) => AuthLoadingPage.page(state.pageKey),
      ),
      stub(AppRoutes.register, 'cadastro'),
      stub(AppRoutes.forgotPassword, 'recuperar'),
      stub(AppRoutes.discover, 'início'),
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
  await tester.pump(const Duration(milliseconds: 30));
  await tester.pump();
  return LoginHarness(auth, analytics, router);
}

void setLoginKeyboard(WidgetTester tester, double height) =>
    tester.view.viewInsets = FakeViewPadding(bottom: height);

/// A capa já parada no lugar.
Future<void> settleCover(WidgetTester tester) => advance(tester, 1600);

/// Abre os campos pelo botão, com o teclado.
Future<void> openLoginForm(
  WidgetTester tester, {
  double keyboard = loginKeyboard,
}) async {
  await tester.tap(find.text('Entrar com e-mail'));
  await tester.pump();
  setLoginKeyboard(tester, keyboard);
  await advance(tester, 1000);
}

Finder get emailField => find.byType(TextField).first;
Finder get passwordField => find.byType(TextField).last;
Finder get enterButton => find.text('Entrar');

Future<void> fillLogin(
  WidgetTester tester, {
  String email = 'bia@email.com',
  String password = 'segredo',
}) async {
  await tester.enterText(emailField, email);
  await tester.enterText(passwordField, password);
  await advance(tester, 700);
}

/// O grip da capa: com os campos abertos só existe o deles.
Finder get coverGrip => find.byWidgetPredicate(
      (widget) => widget is CredentialGrip && widget.semanticLabel != null,
    );

LoginCredentialController loginControllerOf(WidgetTester tester) => tester
    .widget<LoginBackdrop>(find.byType(LoginBackdrop))
    .controller;

LoginCredentialMotion loginMotionOf(WidgetTester tester) =>
    loginControllerOf(tester).motion;

LoginMessages loginMessagesOf(WidgetTester tester) => tester
    .widget<LoginCredentialFields>(
      find.byType(LoginCredentialFields, skipOffstage: false),
    )
    .messages;

/// Arrasta a partir de [from], sem soltar.
Future<TestGesture> dragCredential(
  WidgetTester tester,
  Offset by, {
  Offset? from,
}) async {
  final gesture = await tester.startGesture(from ?? tester.getCenter(coverGrip));
  for (var i = 0; i < 10; i++) {
    await gesture.moveBy(by / 10);
    await tester.pump(const Duration(milliseconds: 16));
  }
  return gesture;
}

Future<void> loadLoginPhoto(WidgetTester tester) async {
  final context = tester.element(find.byType(LoginPage));
  await tester.runAsync(
    () => precacheImage(const AssetImage(kLoginBackdropAsset), context),
  );
  await tester.pump();
}
