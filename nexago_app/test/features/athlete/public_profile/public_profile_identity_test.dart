import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/athlete_public_profile_models.dart';
import 'package:nexago_app/features/athlete/presentation/public_profile/widgets/public_profile_identity.dart';

import 'public_profile_test_support.dart';

const _place = 'Porto Alegre · RS';

PublicProfileIdentity _identity({required String name, String? nickname}) =>
    PublicProfileIdentity(
      profile: testProfile(name: name, nickname: nickname),
      ranking: const AthletePublicRankingSnapshot(),
    );

void main() {
  test('apelido no título, nome completo na linha', () {
    final identity = _identity(name: ' Rafael Monteiro ', nickname: '@Rafa');
    expect(identity.name, 'Rafa');
    expect(identity.caption, 'Rafael Monteiro · $_place');
  });

  test('sem apelido, o nome completo é o título e a linha só tem a cidade', () {
    for (final nickname in [null, '', '  ']) {
      final identity = _identity(name: 'Rafael Monteiro', nickname: nickname);
      expect(identity.name, 'Rafael Monteiro');
      expect(identity.caption, _place);
    }
  });

  test('nome completo igual ao apelido não se repete', () {
    expect(_identity(name: 'Rafa', nickname: 'Rafa').caption, _place);
  });

  test('sem nome completo, ou com uid no lugar, a linha só tem a cidade', () {
    for (final name in ['', 'aB3dE5fG7hI9jK1lM3nO5pQ7rS9t']) {
      final identity = _identity(name: name, nickname: 'Rafa');
      expect(identity.name, 'Rafa');
      expect(identity.caption, _place);
    }
  });

  testWidgets('surrogate solto sai sanitizado e não derruba o Text', (
    tester,
  ) async {
    final broken = 'Rafael ${String.fromCharCode(0xD83D)}';
    for (final (identity, name, caption) in [
      (
        _identity(name: broken, nickname: 'Rafa'),
        'Rafa',
        'Rafael \uFFFD · $_place',
      ),
      (
        _identity(name: 'Rafael Monteiro', nickname: broken),
        'Rafael \uFFFD',
        'Rafael Monteiro · $_place',
      ),
      // Sem apelido, o nome quebrado não reaparece na linha.
      (_identity(name: broken), 'Rafael \uFFFD', _place),
    ]) {
      expect(identity.name, name);
      expect(identity.caption, caption);
      await tester.pumpWidget(
        MaterialApp(
          home: Column(children: [Text(identity.name), Text(identity.caption)]),
        ),
      );
      expect(tester.takeException(), isNull);
    }
  });
}
