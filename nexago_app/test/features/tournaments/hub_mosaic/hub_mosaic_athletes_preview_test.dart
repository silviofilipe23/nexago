import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/features/athlete/data/athlete_discover_repository.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/tournaments/domain/compete_hub_providers.dart';

import 'hub_mosaic_extra_test_support.dart';

class _FakeUser extends Fake implements User {
  _FakeUser(this.uid);

  @override
  final String uid;

  @override
  Future<String?> getIdToken([bool forceRefresh = false]) async => 'token';
}

class _FakeAuth extends Fake implements FirebaseAuth {
  @override
  User? currentUser = _FakeUser('eu');
}

/// Conta as buscas da prévia e guarda quem estava olhando em cada uma.
class _FakeRepository extends Fake implements AthleteDiscoverRepository {
  final fetches = <({String? uid, String? viewer})>[];

  @override
  Future<List<AthleteProfile>> fetchHubAthletesPreview({
    required AthleteProfile? viewer,
    required String? currentUserId,
    int previewCount = 10,
    int regionalPoolSize = 50,
    int randomPoolSize = 40,
  }) async {
    fetches.add((uid: currentUserId, viewer: viewer?.name));
    return [profileOf('a', 'Nina Prates')];
  }
}

void main() {
  late _FakeRepository repository;
  late _FakeAuth auth;
  late StreamController<User?> session;
  late StreamController<AthleteProfile?> profile;

  setUp(() {
    repository = _FakeRepository();
    auth = _FakeAuth();
    session = StreamController<User?>();
    profile = StreamController<AthleteProfile?>();
    addTearDown(session.close);
    addTearDown(profile.close);
  });

  /// Uma visita ao Hub: conta já conhecida, prévia e perfil com ouvinte.
  Future<ProviderContainer> visit() async {
    final container = ProviderContainer(
      overrides: [
        firebaseAuthProvider.overrideWithValue(auth),
        authProvider.overrideWith((ref) => session.stream),
        athleteProfileProvider.overrideWith((ref) => profile.stream),
        athleteDiscoverRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);
    container.listen(authProvider, (_, _) {});
    container.listen(athleteProfileProvider, (_, _) {});
    session.add(auth.currentUser);
    await pumpEventQueue();
    container.listen(competeHubAthletesPreviewProvider, (_, _) {});
    return container;
  }

  test('gravar no perfil não busca a prévia de novo', () async {
    final container = await visit();
    profile.add(profileOf('eu', 'Versão 1'));
    await pumpEventQueue();
    expect(repository.fetches, [(uid: 'eu', viewer: 'Versão 1')]);

    for (final name in ['Versão 2', 'Versão 3']) {
      profile.add(profileOf('eu', name));
      await pumpEventQueue();
    }

    expect(
      container.read(athleteProfileProvider).valueOrNull?.name,
      'Versão 3',
    );
    expect(repository.fetches, hasLength(1));
  });

  test('perfil com erro: a prévia sai assim mesmo, sem região', () async {
    final container = await visit();
    profile.addError(Exception('sem permissão'));
    await pumpEventQueue();

    expect(repository.fetches, [(uid: 'eu', viewer: null)]);
    expect(
      container.read(competeHubAthletesPreviewProvider).valueOrNull,
      hasLength(1),
    );
  });

  test('trocar de conta busca de novo', () async {
    await visit();
    profile.add(profileOf('eu', 'Eu'));
    await pumpEventQueue();

    auth.currentUser = _FakeUser('outra');
    session.add(auth.currentUser);
    await pumpEventQueue();

    expect(repository.fetches.map((f) => f.uid), ['eu', 'outra']);
  });
}
