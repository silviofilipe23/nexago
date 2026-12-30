import 'dart:async';

import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/biometric/biometric_app_gate.dart';
import 'package:nexago_app/core/biometric/biometric_gate_indicator.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/auth/domain/post_login_bootstrap.dart';

Future<StreamController<AthleteProfile?>> _pumpGate(
  WidgetTester tester, {
  bool loaderOnScreen = false,
}) async {
  final profile = StreamController<AthleteProfile?>();
  addTearDown(profile.close);
  final container = ProviderContainer(
    overrides: [
      firebaseAuthProvider.overrideWithValue(
        MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: 'u1')),
      ),
      athleteProfileProvider.overrideWith((ref) => profile.stream),
    ],
  );
  addTearDown(container.dispose);
  await container.read(authProvider.future);
  // O bootstrap nasce pendente: fora da tela de abertura ele já concluiu.
  if (!loaderOnScreen) {
    container.read(sessionBootstrapProvider.notifier).markComplete();
  }
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const BiometricAppGate(
        child: MaterialApp(home: Scaffold(body: Text('app'))),
      ),
    ),
  );
  await tester.pump();
  return profile;
}

void main() {
  testWidgets('com o perfil carregando mostra a marca sobre o véu', (
    tester,
  ) async {
    final profile = await _pumpGate(tester);

    expect(find.byType(BiometricGateIndicator), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('app').hitTestable(), findsNothing);
    expect(tester.binding.hasScheduledFrame, isTrue);

    profile.add(null);
    await tester.pumpAndSettle();
    expect(find.byType(BiometricGateIndicator), findsNothing);
    expect(find.text('app').hitTestable(), findsOneWidget);
  });

  testWidgets('com o loader na tela o véu não cobre a credencial', (
    tester,
  ) async {
    await _pumpGate(tester, loaderOnScreen: true);

    expect(find.byType(BiometricGateIndicator), findsNothing);
    expect(find.text('app').hitTestable(), findsOneWidget);
  });

  testWidgets('com "reduzir movimento" a marca fica parada', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    await _pumpGate(tester);
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(BiometricGateIndicator), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
