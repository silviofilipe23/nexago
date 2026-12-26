import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/athlete/presentation/public_profile/widgets/public_profile_cover.dart';

import 'public_profile/public_profile_test_support.dart';

void main() {
  setUpAll(setUpPublicProfileTests);

  Future<void> open(WidgetTester tester, AthleteProfile profile) async {
    usePublicProfileScreen(tester);
    // Página nova a cada perfil: o provedor antigo não pode responder.
    await tester.pumpWidget(const SizedBox.shrink());
    await PublicProfileHarness(tester).open(profile: profile);
  }

  AthleteProfile perfil({String? sportCode, String? cover}) => AthleteProfile(
        id: 'u1',
        name: 'Ygor',
        sport: 'Vôlei de praia',
        primarySportFirestoreId: sportCode,
        coverPhotoUrl: cover,
        level: 'Iniciante 1',
        city: 'Goiânia',
      );

  String? assetDaCapa(WidgetTester tester) {
    final imgs = tester.widgetList<Image>(
      find.descendant(
        of: find.byType(PublicProfileCover),
        matching: find.byType(Image),
      ),
    );
    for (final i in imgs) {
      final p = i.image;
      if (p is AssetImage && p.assetName.contains('/sports/')) {
        return p.assetName;
      }
    }
    return null;
  }

  testWidgets('sem capa própria usa a arte do esporte principal', (
    tester,
  ) async {
    await open(tester, perfil(sportCode: 'VOLEI_PRAIA'));

    expect(assetDaCapa(tester), 'assets/images/sports/volei_praia.webp');
  });

  testWidgets('cada esporte traz a sua arte, não uma só genérica', (
    tester,
  ) async {
    await open(tester, perfil(sportCode: 'BASQUETE'));
    expect(assetDaCapa(tester), contains('basquete'));

    await open(tester, perfil(sportCode: 'CORRIDA'));
    expect(assetDaCapa(tester), contains('corrida'));
  });

  testWidgets('esporte sem arte cai no fundo pintado, não em imagem quebrada', (
    tester,
  ) async {
    // OUTROS não tem arte e nunca terá. Perfil legado pode nem ter esporte.
    for (final code in ['OUTROS', null]) {
      await open(tester, perfil(sportCode: code));

      expect(tester.takeException(), isNull);
      expect(assetDaCapa(tester), isNull, reason: 'para $code');
    }
  });
}
