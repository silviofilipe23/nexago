import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/router/app_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/auth/domain/post_login_bootstrap.dart';
import 'package:nexago_app/features/auth/presentation/auth_loading_page.dart';

String _location(GoRouter router) =>
    router.routerDelegate.currentConfiguration.uri.path;

/// O app abrindo com o router de verdade: a sessão chega depois, como no
/// aparelho.
Future<(GoRouter, StreamController<User?>, List<int>)> _openApp(
  WidgetTester tester,
) async {
  final session = StreamController<User?>();
  addTearDown(session.close);
  final loads = <int>[];
  final container = ProviderContainer(
    overrides: [
      authProvider.overrideWith((ref) => session.stream),
      athleteProfileProvider.overrideWith(
        (ref) => const Stream<AthleteProfile?>.empty(),
      ),
      runPostLoginBootstrapProvider.overrideWithValue(({onProgress}) {
        loads.add(loads.length);
        return Completer<PostLoginBootstrapResult>().future;
      }),
    ],
  );
  addTearDown(container.dispose);
  final router = container.read(goRouterProvider);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
    ),
  );
  await tester.pump();
  return (router, session, loads);
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 30));
}

void main() {
  testWidgets('abrir o app mostra a tela de carregamento antes da Início, '
      'mesmo com a sessão ainda sendo lida', (tester) async {
    final (router, _, loads) = await _openApp(tester);

    expect(_location(router), AppRoutes.authLoading);
    expect(find.byType(AuthLoadingPage), findsOneWidget);
    expect(loads, isEmpty);
    await _close(tester);
  });

  testWidgets('sessão restaurada: a tela de carregamento fica e carrega', (
    tester,
  ) async {
    final (router, session, loads) = await _openApp(tester);

    session.add(MockUser(uid: 'u1', displayName: 'Bia Martins'));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    expect(_location(router), AppRoutes.authLoading);
    expect(loads, hasLength(1));
    await _close(tester);
  });
}
