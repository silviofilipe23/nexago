import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/athlete_public_profile_models.dart';
import 'package:nexago_app/features/athlete/presentation/public_profile/widgets/public_profile_identity.dart';

import 'public_profile_test_support.dart';

String _nameOf(String fullName) => PublicProfileIdentity(
      profile: testProfile(name: fullName),
      ranking: const AthletePublicRankingSnapshot(),
    ).name;

void main() {
  test('nome completo normal fica como está', () {
    expect(_nameOf(' Rafael Monteiro '), 'Rafael Monteiro');
  });

  test('sem nome completo, o nome exibido (apelido)', () {
    expect(_nameOf(''), 'rafamonteiro');
    expect(_nameOf('   '), 'rafamonteiro');
  });

  test('uid no lugar do nome não vira título', () {
    expect(_nameOf('aB3dE5fG7hI9jK1lM3nO5pQ7rS9t'), 'rafamonteiro');
  });

  testWidgets('surrogate solto sai sanitizado e não derruba o Text', (
    tester,
  ) async {
    final name = _nameOf('Rafael ${String.fromCharCode(0xD83D)}');
    expect(name, 'Rafael \uFFFD');

    await tester.pumpWidget(MaterialApp(home: Text(name)));
    expect(tester.takeException(), isNull);
    expect(find.text(name), findsOneWidget);
  });
}
