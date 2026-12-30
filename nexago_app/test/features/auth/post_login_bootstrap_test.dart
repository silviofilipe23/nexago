import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/features/auth/domain/post_login_bootstrap.dart';

void main() {
  group('runPostLoginBootstrap timing', () {
    test('minimum duration is a brief brand flash, not a wait', () {
      // O piso existe só pra evitar flicker quando os dados voltam quase
      // instantâneos — não deve voltar a ser uma espera artificial longa.
      expect(
        kPostLoginBootstrapMinDuration.inMilliseconds,
        lessThanOrEqualTo(1000),
      );
    });

    test('bootstrap timeout stays well above the minimum floor', () {
      expect(
        kPostLoginBootstrapTimeout,
        greaterThan(kPostLoginBootstrapMinDuration),
      );
    });
  });

  group('SessionBootstrapState', () {
    test('pending and complete are distinct', () {
      expect(
          SessionBootstrapState.pending, isNot(SessionBootstrapState.complete));
    });
  });

  group('sessionBootstrapProvider', () {
    (ProviderContainer, StreamController<User?>) open() {
      final auth = StreamController<User?>();
      addTearDown(auth.close);
      final container = ProviderContainer(
        overrides: [authProvider.overrideWith((ref) => auth.stream)],
      );
      addTearDown(container.dispose);
      final session = container.listen(sessionBootstrapProvider, (_, _) {});
      addTearDown(session.close);
      return (container, auth);
    }

    test('toda abertura do app nasce pendente, mesmo com a sessão lendo', () {
      final (container, _) = open();

      expect(
        container.read(sessionBootstrapProvider),
        SessionBootstrapState.pending,
      );
    });

    test(
        'sessão que já estava no aparelho continua pendente e conta como '
        'restaurada', () async {
      final (container, auth) = open();

      auth.add(MockUser(uid: 'u1'));
      await container.read(authProvider.future);

      final notifier = container.read(sessionBootstrapProvider.notifier);
      expect(
        container.read(sessionBootstrapProvider),
        SessionBootstrapState.pending,
      );
      expect(notifier.sessionRestored, isTrue);
    });

    test('login feito com o app aberto não é sessão restaurada', () async {
      final (container, auth) = open();
      auth.add(null);
      await container.read(authProvider.future);
      final notifier = container.read(sessionBootstrapProvider.notifier)
        ..markComplete();

      auth.add(MockUser(uid: 'u1'));
      await Future<void>.delayed(Duration.zero);

      expect(notifier.sessionRestored, isFalse);
      expect(
        container.read(sessionBootstrapProvider),
        SessionBootstrapState.pending,
      );
    });
  });

  group('shouldBootstrapForAuthTransition', () {
    test(
        'cold start: the first auth resolution is not a transition (the '
        'state is already born pending)', () {
      // Sessão restaurada no cold start.
      expect(
        shouldBootstrapForAuthTransition(
          sawFirstAuthState: false,
          hadUser: false,
          hasUser: true,
        ),
        isFalse,
      );
      // Sem sessão no cold start.
      expect(
        shouldBootstrapForAuthTransition(
          sawFirstAuthState: false,
          hadUser: false,
          hasUser: false,
        ),
        isFalse,
      );
    });

    test('login while the app is running triggers the bootstrap screen', () {
      expect(
        shouldBootstrapForAuthTransition(
          sawFirstAuthState: true,
          hadUser: false,
          hasUser: true,
        ),
        isTrue,
      );
    });

    test('logout triggers pending so the next login shows the screen', () {
      expect(
        shouldBootstrapForAuthTransition(
          sawFirstAuthState: true,
          hadUser: true,
          hasUser: false,
        ),
        isTrue,
      );
    });

    test('a user→user re-emission does not re-trigger the screen', () {
      expect(
        shouldBootstrapForAuthTransition(
          sawFirstAuthState: true,
          hadUser: true,
          hasUser: true,
        ),
        isFalse,
      );
    });
  });
}
