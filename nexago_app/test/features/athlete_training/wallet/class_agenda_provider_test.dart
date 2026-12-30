import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/auth/auth_providers.dart';
import 'package:nexago_app/features/athlete/data/class_agenda_repository.dart';
import 'package:nexago_app/features/athlete/domain/agenda/athlete_agenda_providers.dart';
import 'package:nexago_app/features/athlete/domain/agenda/class_agenda_entry.dart';

import 'wallet_fixtures.dart';

class _Repository extends Fake implements ClassAgendaRepository {
  bool fails = false;

  @override
  Future<List<ClassAgendaEntry>> fetchMyClasses() async =>
      fails ? throw Exception('sem rede') : [walletClass('2026-12-28')];
}

class _User extends Fake implements User {
  _User(this.uid);

  @override
  final String uid;
}

void main() {
  (ProviderContainer, _Repository, StreamController<User?>) open() {
    final repository = _Repository();
    final users = StreamController<User?>();
    final container = ProviderContainer(
      overrides: [
        classAgendaRepositoryProvider.overrideWithValue(repository),
        authProvider.overrideWith((ref) => users.stream),
      ],
    )..listen(myClassAgendaProvider, (_, _) {});
    addTearDown(container.dispose);
    addTearDown(users.close);
    return (container, repository, users);
  }

  test('trocar de conta sem rede não mostra as aulas da outra', () async {
    final (container, repository, users) = open();
    users.add(_User('a'));
    await container.read(authProvider.future);
    expect(await container.read(myClassAgendaProvider.future), hasLength(1));
    repository.fails = true;
    users.add(_User('b'));
    await pumpEventQueue();
    expect(await container.read(myClassAgendaProvider.future), isEmpty);
  });

  test('recarregar sem rede mantém as aulas que já estavam lá', () async {
    final (container, repository, users) = open();
    users.add(_User('a'));
    await container.read(authProvider.future);
    final before = await container.read(myClassAgendaProvider.future);
    expect(before, hasLength(1));
    repository.fails = true;
    container.invalidate(myClassAgendaProvider);
    expect(await container.read(myClassAgendaProvider.future), same(before));
  });
}
