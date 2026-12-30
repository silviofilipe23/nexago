import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/auth/active_role_providers.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/core/profiles/users_repository.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/athlete/domain/athlete_public_profile_models.dart';
import 'package:nexago_app/features/athlete/domain/athlete_public_profile_providers.dart';
import 'package:nexago_app/features/auth/domain/post_login_bootstrap.dart';

class _FakeUsers extends Fake implements UsersRepository {
  @override
  Future<void> ensureSignupUserDoc({
    required String uid,
    String? email,
    String? fullName,
  }) async {}
}

// MockUser é @immutable só no papel (tem campos mutáveis internos).
// ignore: must_be_immutable
class _OfflineUser extends MockUser {
  _OfflineUser() : super(uid: 'u1');

  @override
  Future<IdTokenResult> getIdTokenResult([bool forceRefresh = false]) =>
      Future.error(FirebaseAuthException(code: 'network-request-failed'));
}

/// Só tem o token guardado no aparelho: renovar pede rede e falha.
// ignore: must_be_immutable
class _CachedTokenUser extends MockUser {
  _CachedTokenUser() : super(uid: 'u1');

  final List<bool> refreshes = [];

  @override
  Future<IdTokenResult> getIdTokenResult([bool forceRefresh = false]) {
    refreshes.add(forceRefresh);
    if (forceRefresh) {
      return Future.error(
        FirebaseAuthException(code: 'network-request-failed'),
      );
    }
    return super.getIdTokenResult();
  }
}

/// Roda o bootstrap de verdade e devolve o que ele relatou, em ordem. Com
/// [restored] a sessão já está no aparelho quando o app abre; sem, o login
/// acontece com o app aberto.
Future<({List<String> steps, PostLoginBootstrapResult result})> _run({
  MockUser? user,
  Stream<AthleteProfile?> Function()? profile,
  Object? accessError,
  bool restored = false,
}) async {
  final auth = MockFirebaseAuth(
    signedIn: restored,
    mockUser: user ?? MockUser(uid: 'u1'),
  );
  final container = ProviderContainer(
    overrides: [
      firebaseAuthProvider.overrideWithValue(auth),
      usersRepositoryProvider.overrideWithValue(_FakeUsers()),
      athleteProfileProvider.overrideWith(
        (ref) => profile?.call() ?? Stream.value(null),
      ),
      athletePublicRankingProvider.overrideWith(
        (ref, id) async => const AthletePublicRankingSnapshot(),
      ),
      if (accessError != null)
        availableMobileRolesProvider.overrideWith(
          (ref) async => throw accessError,
        ),
    ],
  );
  addTearDown(container.dispose);
  final session = container.listen(sessionBootstrapProvider, (_, _) {});
  addTearDown(session.close);
  await container.read(authProvider.future);
  if (!restored) {
    await auth.signInWithCustomToken('token');
    await Future<void>.delayed(Duration.zero);
  }

  final steps = <String>[];
  final result = await container.read(runPostLoginBootstrapProvider)(
    onProgress: (step, phase) => steps.add('${step.name} ${phase.name}'),
  );
  return (steps: steps, result: result);
}

void main() {
  test('relata cada passo começando e terminando, em ordem', () async {
    final run = await _run();

    expect(run.result.success, isTrue);
    expect(run.steps, [
      'account started',
      'account finished',
      'access started',
      'access finished',
      'profile started',
      'profile finished',
    ]);
  });

  test('sem rede para o token, a conta não termina', () async {
    final run = await _run(user: _OfflineUser());

    expect(run.result.success, isFalse);
    expect(run.steps, ['account started']);
  });

  test('sessão restaurada abre com o token guardado, sem depender da rede',
      () async {
    final user = _CachedTokenUser();

    final run = await _run(user: user, restored: true);

    expect(run.result.success, isTrue);
    expect(run.steps.last, 'profile finished');
    expect(user.refreshes, isNot(contains(true)));
  });

  test('login feito agora renova o token', () async {
    final user = _CachedTokenUser();

    final run = await _run(user: user);

    expect(user.refreshes.first, isTrue);
    expect(run.result.success, isFalse);
  });

  test('erro nos papéis para em acesso', () async {
    final run = await _run(accessError: StateError('rede caiu'));

    expect(run.result.success, isFalse);
    expect(run.steps.last, 'access started');
  });

  test('perfil que não carrega segue adiante, mas não conta como feito',
      () async {
    final run = await _run(
      profile: () => Stream.error(StateError('rede caiu')),
    );

    expect(run.result.success, isTrue);
    expect(run.steps.last, 'profile started');
  });
}
