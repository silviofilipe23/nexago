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
import 'package:nexago_app/core/ui/toast/app_toast_host.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/athlete/onboarding/domain/athlete_onboarding_draft.dart';
import 'package:nexago_app/features/athlete/onboarding/domain/athlete_onboarding_providers.dart';
import 'package:nexago_app/features/auth/presentation/account_created/account_created_entrance.dart';
import 'package:nexago_app/features/auth/presentation/account_created/account_created_look.dart';
import 'package:nexago_app/features/auth/presentation/account_created/account_created_sheet_surface.dart';
import 'package:nexago_app/features/auth/register_page.dart';

class AccountCreatedHarness {
  AccountCreatedHarness(this.container, this.router);

  final ProviderContainer container;
  final GoRouter router;

  String get location => router.state.uri.toString();
  AthleteOnboardingDraft get draft =>
      container.read(athleteOnboardingDraftProvider);
}

const Size phone = Size(390, 844);
const FakeViewPadding phoneSafeArea = FakeViewPadding(top: 47, bottom: 34);

/// Abre `/register?step=success` como quem volta à tela pelo endereço: com a
/// sessão aberta e o formulário vazio.
Future<AccountCreatedHarness> pumpAccountCreated(
  WidgetTester tester, {
  String? email = 'marina@email.com',
  Stream<AthleteProfile?>? profile,
  Future<void> Function()? signOut,
  ThemeMode mode = ThemeMode.dark,
  bool reduceMotion = false,
  Size size = phone,
  FakeViewPadding safeArea = phoneSafeArea,
  double textScale = 1,
  bool settled = true,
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

  final container = ProviderContainer(
    overrides: [
      firebaseAuthProvider.overrideWithValue(
        MockFirebaseAuth(
          signedIn: true,
          mockUser: _SessionUser(sessionEmail: email),
        ),
      ),
      athleteProfileProvider
          .overrideWith((ref) => profile ?? Stream.value(null)),
      if (signOut != null) appSignOutProvider.overrideWithValue(signOut),
    ],
  );
  addTearDown(container.dispose);
  await container.read(authProvider.future);
  if (profile == null) await container.read(athleteProfileProvider.future);

  GoRoute page(String path) => GoRoute(
        path: path,
        builder: (_, _) => Scaffold(body: Center(child: Text(path))),
      );
  final router = GoRouter(
    initialLocation: '${AppRoutes.register}?step=success',
    routes: [
      GoRoute(
        path: AppRoutes.register,
        builder: (_, _) => const RegisterPage(),
      ),
      page(AppRoutes.login),
      page(AppRoutes.athleteOnboardingWelcome),
      page(AppRoutes.athleteOnboardingPrimarySport),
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
            AppTextScale(child: AppToastHost(child: child ?? const SizedBox())),
      ),
    ),
  );
  await tester.runAsync(
    () => precacheImage(
      const AssetImage(AccountCreatedLook.photo),
      tester.element(find.byType(RegisterPage)),
    ),
  );
  await tester.pump();
  if (settled) await finishEntrance(tester);
  return AccountCreatedHarness(container, router);
}

Future<void> finishEntrance(WidgetTester tester) async {
  await tester.pump(AccountCreatedEntrance.duration);
  await tester.pump(const Duration(milliseconds: 16));
}

final Finder grab = find.byKey(const Key('account-created-grab'));

/// O alto da folha na tela.
double sheetTop(WidgetTester tester) =>
    tester.getTopLeft(find.byType(AccountCreatedSheetSurface)).dy;

/// Toca na pega, no alto da folha, e espera a folha chegar.
Future<void> tapGrab(WidgetTester tester) async {
  await tester.tapAt(tester.getTopLeft(grab) + const Offset(120, 12));
  await advanceFrames(tester, 700);
}

Future<void> advanceFrames(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 16) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// O `MockUser` troca e-mail ausente por um inventado.
// ignore: must_be_immutable, como o MockUser.
class _SessionUser extends MockUser {
  _SessionUser({required this.sessionEmail}) : super(uid: 'u1');

  final String? sessionEmail;

  @override
  String? get email => sessionEmail;
}

Future<void> loadAccountCreatedFonts() async {
  final sora = FontLoader('Sora')
    ..addFont(rootBundle.load('assets/fonts/Sora/Sora-Variable.ttf'));
  final mono = FontLoader('JetBrains Mono')
    ..addFont(
      rootBundle.load('assets/fonts/JetBrainsMono/JetBrainsMono-SemiBold.ttf'),
    );
  await Future.wait([sora.load(), mono.load()]);
}
